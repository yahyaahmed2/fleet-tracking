import assert from "node:assert/strict";
import test from "node:test";
import {
    createAccessToken,
    verifyAccessToken
} from "../../../../packages/shared/src/auth-token.js";
import {
    hashPassword,
    loginUser,
    verifyPassword
} from "../services/auth.service.js";
import { createAuthenticationMiddleware, requireAdmin } from "../middleware/authentication.js";
import { UserModel } from "../models/user.model.js";
import { DeviceInviteModel } from "../models/device-invite.model.js";
import { DeviceModel } from "../models/device.model.js";
import { RoleModel } from "../models/role.model.js";
import { registerUser } from "../services/auth.service.js";
import { makeResponse } from "./test-utils.js";

process.env.JWT_SECRET = "test-only-secret-with-at-least-32-bytes";

test("hashes passwords and verifies only the matching password", async () => {
    const passwordHash = await hashPassword("private-password");
    assert.notEqual(passwordHash, "private-password");
    assert.equal(await verifyPassword("private-password", passwordHash), true);
    assert.equal(await verifyPassword("wrong-password", passwordHash), false);
});

test("login includes the populated admin role in the session", async () => {
    const originalFindOne = UserModel.findOne;
    const passwordHash = await hashPassword("admin-password");
    const user = {
        _id: { toString: () => "admin-1" },
        email: "admin@example.com",
        passwordHash,
        role: { name: "admin" }
    };
    UserModel.findOne = () => ({
        populate(options) {
            assert.deepEqual(options, { path: "role", select: "name" });
            return this;
        },
        select: async () => user
    });
    try {
        const session = await loginUser("admin@example.com", "admin-password");
        assert.deepEqual(session.user, {
            id: "admin-1",
            email: "admin@example.com",
            role: "admin"
        });
        assert.equal(verifyAccessToken(session.token)?.role, "admin");
    } finally {
        UserModel.findOne = originalFindOne;
    }
});

test("signs access tokens and rejects tampered or malformed tokens", () => {
    const token = createAccessToken({ id: "user-1", email: "driver@example.com", role: "user" });
    assert.deepEqual(verifyAccessToken(token), {
        id: "user-1",
        email: "driver@example.com",
        role: "user"
    });
    const parts = token.split(".");
    const signature = parts[2];
    parts[2] = `${signature.slice(0, -1)}${signature.at(-1) === "x" ? "y" : "x"}`;
    assert.equal(verifyAccessToken(parts.join(".")), undefined);
    assert.equal(verifyAccessToken("not-a-token"), undefined);
    assert.deepEqual(
        verifyAccessToken(createAccessToken({
            id: "user-1",
            email: "driver@example.com",
            role: "superadmin"
        })),
        { id: "user-1", email: "driver@example.com", role: "superadmin" }
    );
});

test("requires a bearer token before continuing", () => {
    const middleware = createAuthenticationMiddleware(() => undefined);
    const result = makeResponse();
    let continued = false;
    middleware({ get: () => undefined }, result.response, () => { continued = true; });
    assert.equal(result.statusCode, 401);
    assert.deepEqual(result.body, { error: "Authentication is required." });
    assert.equal(continued, false);
});

test("attaches verified user identity to the request", () => {
    const middleware = createAuthenticationMiddleware((token) =>
        token === "valid-token"
            ? { id: "user-1", email: "driver@example.com", role: "user" }
            : undefined
    );
    const request = { get: () => "Bearer valid-token" };
    const result = makeResponse();
    let continued = false;
    middleware(request, result.response, () => { continued = true; });
    assert.equal(continued, true);
    assert.deepEqual(request.user, {
        id: "user-1",
        email: "driver@example.com",
        role: "user"
    });
});

test("allows only admins through the admin guard", () => {
    const result = makeResponse();
    let continued = false;
    requireAdmin({ user: { role: "user" } }, result.response, () => { continued = true; });
    assert.equal(result.statusCode, 403);
    assert.deepEqual(result.body, { error: "Administrator access is required." });
    assert.equal(continued, false);

    const adminResult = makeResponse();
    requireAdmin({ user: { role: "admin" } }, adminResult.response, () => { continued = true; });
    assert.equal(continued, true);
});

test("redeems an invitation once and assigns its devices to the MongoDB user", async () => {
    const originalInviteConfig = process.env.DEVICE_INVITES;
    const originals = {
        createUser: UserModel.create,
        createInvite: DeviceInviteModel.create,
        updateDevices: DeviceModel.updateMany,
        findRole: RoleModel.findOne
    };
    const updates = [];
    const invites = [];
    const createdUsers = [];
    process.env.DEVICE_INVITES = JSON.stringify({
        "single-use-fleet-code": ["TRK-0001", "TRK-0002"]
    });
    UserModel.create = async (input) => {
        createdUsers.push(input);
        return {
            _id: { toString: () => "user-1" },
            email: input.email,
            role: input.role,
            deviceIds: input.deviceIds
        };
    };
    DeviceInviteModel.create = async (invite) => { invites.push(invite); };
    DeviceModel.updateMany = async (...args) => { updates.push(args); };
    RoleModel.findOne = () => ({
        lean: async () => ({
            _id: { toString: () => "507f1f77bcf86cd799439012" },
            name: "user"
        })
    });
    try {
        const session = await registerUser(
            "driver@example.com",
            "password-123",
            "single-use-fleet-code"
        );
        assert.deepEqual(session.user, {
            id: "user-1",
            email: "driver@example.com",
            role: "user"
        });
        assert.equal(verifyAccessToken(session.token)?.id, "user-1");
        assert.equal(verifyAccessToken(session.token)?.role, "user");
        assert.equal(createdUsers[0].role.toString(), "507f1f77bcf86cd799439012");
        assert.equal(invites.length, 1);
        assert.equal(invites[0].ownerId.toString(), "user-1");
        assert.deepEqual(updates[0][0]._id, { $in: ["TRK-0001", "TRK-0002"] });
        assert.equal(updates[0][1].$set.ownerId.toString(), "user-1");
        assert.equal(updates[0][0].$or[2].ownerId.toString(), "user-1");
    } finally {
        if (originalInviteConfig === undefined) {
            delete process.env.DEVICE_INVITES;
        } else {
            process.env.DEVICE_INVITES = originalInviteConfig;
        }
        UserModel.create = originals.createUser;
        DeviceInviteModel.create = originals.createInvite;
        DeviceModel.updateMany = originals.updateDevices;
        RoleModel.findOne = originals.findRole;
    }
});
