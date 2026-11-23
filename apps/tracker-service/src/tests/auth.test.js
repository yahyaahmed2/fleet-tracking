import assert from "node:assert/strict";
import test from "node:test";
import {
    createAccessToken,
    verifyAccessToken
} from "../services/auth-token.service.js";
import {
    hashPassword,
    verifyPassword
} from "../services/auth.service.js";
import { createAuthenticationMiddleware } from "../middleware/authentication.js";
import { UserModel } from "../models/user.model.js";
import { DeviceInviteModel } from "../models/device-invite.model.js";
import { DeviceModel } from "../models/device.model.js";
import { registerUser } from "../services/auth.service.js";
import { makeResponse } from "./test-utils.js";

process.env.JWT_SECRET = "test-only-secret-with-at-least-32-bytes";

test("hashes passwords and verifies only the matching password", async () => {
    const passwordHash = await hashPassword("private-password");
    assert.notEqual(passwordHash, "private-password");
    assert.equal(await verifyPassword("private-password", passwordHash), true);
    assert.equal(await verifyPassword("wrong-password", passwordHash), false);
});

test("signs access tokens and rejects tampered or malformed tokens", () => {
    const token = createAccessToken({ id: "user-1", email: "driver@example.com" });
    assert.deepEqual(verifyAccessToken(token), {
        id: "user-1",
        email: "driver@example.com"
    });
    const parts = token.split(".");
    const signature = parts[2];
    parts[2] = `${signature.slice(0, -1)}${signature.at(-1) === "x" ? "y" : "x"}`;
    assert.equal(verifyAccessToken(parts.join(".")), undefined);
    assert.equal(verifyAccessToken("not-a-token"), undefined);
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
        token === "valid-token" ? { id: "user-1", email: "driver@example.com" } : undefined
    );
    const request = { get: () => "Bearer valid-token" };
    const result = makeResponse();
    let continued = false;
    middleware(request, result.response, () => { continued = true; });
    assert.equal(continued, true);
    assert.deepEqual(request.user, { id: "user-1", email: "driver@example.com" });
});

test("redeems an invitation once and assigns its devices to the MongoDB user", async () => {
    const originalInviteConfig = process.env.DEVICE_INVITES;
    const originals = {
        createUser: UserModel.create,
        createInvite: DeviceInviteModel.create,
        updateDevices: DeviceModel.updateMany
    };
    const updates = [];
    const invites = [];
    process.env.DEVICE_INVITES = JSON.stringify({
        "single-use-fleet-code": ["TRK-0001", "TRK-0002"]
    });
    UserModel.create = async (input) => ({
        _id: { toString: () => "user-1" },
        email: input.email,
        deviceIds: input.deviceIds
    });
    DeviceInviteModel.create = async (invite) => { invites.push(invite); };
    DeviceModel.updateMany = async (...args) => { updates.push(args); };
    try {
        const session = await registerUser(
            "driver@example.com",
            "password-123",
            "single-use-fleet-code"
        );
        assert.equal(verifyAccessToken(session.token)?.id, "user-1");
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
    }
});
