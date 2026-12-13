import { promisify } from "node:util";
import { createHash, randomBytes, scrypt as scryptCallback, timingSafeEqual } from "node:crypto";
import { UserModel } from "../models/user.model.js";
import { DeviceModel } from "../models/device.model.js";
import { DeviceInviteModel } from "../models/device-invite.model.js";
import { getRoleByName } from "../models/role.model.js";
import { assertJwtSecretConfigured, createAccessToken } from "@fleet/shared/src/auth-token.js";

const scrypt = promisify(scryptCallback);
const PASSWORD_KEY_LENGTH = 64;

export async function hashPassword(password) {
    const salt = randomBytes(16).toString("hex");
    const derivedKey = await scrypt(password, salt, PASSWORD_KEY_LENGTH);
    return `scrypt$${salt}$${derivedKey.toString("hex")}`;
}

export async function verifyPassword(password, passwordHash) {
    const [algorithm, salt, encodedHash] = passwordHash.split("$");
    if (algorithm !== "scrypt" || !salt || !encodedHash) {
        return false;
    }
    const expected = Buffer.from(encodedHash, "hex");
    if (expected.length !== PASSWORD_KEY_LENGTH) {
        return false;
    }
    const actual = await scrypt(password, salt, PASSWORD_KEY_LENGTH);
    return timingSafeEqual(actual, expected);
}

function configuredInviteDeviceIds(invitationCode) {
    if (invitationCode === undefined) {
        return [];
    }
    const configuration = process.env.DEVICE_INVITES ?? "{}";
    let invitations;
    try {
        invitations = JSON.parse(configuration);
    } catch (error) {
        throw new Error("DEVICE_INVITES must contain a valid JSON object.", { cause: error });
    }
    if (typeof invitations !== "object" || invitations === null || Array.isArray(invitations)) {
        throw new Error("DEVICE_INVITES must contain a JSON object mapping codes to device ID arrays.");
    }
    const ids = invitations[invitationCode];
    if (!Array.isArray(ids) || ids.some((id) => typeof id !== "string" || id.trim() === "")) {
        return undefined;
    }
    return [...new Set(ids)];
}

async function applyConfiguredDeviceOwnership(user) {
    const deviceIds = user.deviceIds ?? [];
    if (deviceIds.length === 0) {
        return;
    }
    await DeviceModel.updateMany(
        {
            _id: { $in: deviceIds },
            $or: [{ ownerId: null }, { ownerId: { $exists: false } }, { ownerId: user._id }]
        },
        { $set: { ownerId: user._id } }
    );
}

function roleNameFor(user) {
    if (typeof user.role === "object" && user.role !== null && typeof user.role.name === "string") {
        return user.role.name;
    }
    return typeof user.role === "string" ? user.role : "user";
}

function sessionFor(user) {
    const roleName = roleNameFor(user);
    const sessionUser = {
        id: user._id.toString(),
        email: user.email,
        role: roleName
    };
    return { token: createAccessToken(sessionUser), user: sessionUser };
}

export async function registerUser(email, password, invitationCode) {
    assertJwtSecretConfigured();
    const deviceIds = configuredInviteDeviceIds(invitationCode);
    if (!deviceIds) {
        return { invalidInvitation: true };
    }
    const userRole = await getRoleByName("user");
    if (!userRole) {
        throw new Error("The user role is not configured.");
    }
    const user = await UserModel.create({
        email,
        passwordHash: await hashPassword(password),
        role: userRole._id,
        deviceIds
    });
    if (invitationCode !== undefined) {
        const codeHash = createHash("sha256").update(invitationCode).digest("hex");
        try {
            await DeviceInviteModel.create({ _id: codeHash, ownerId: user._id });
        } catch (error) {
            if (error?.code === 11000) {
                await UserModel.deleteOne({ _id: user._id });
                return { invitationUsed: true };
            }
            throw error;
        }
    }
    await applyConfiguredDeviceOwnership(user);
    return sessionFor(user);
}

export async function loginUser(email, password) {
    assertJwtSecretConfigured();
    const user = await UserModel.findOne({ email })
        .populate({ path: "role", select: "name" })
        .select("+passwordHash");
    if (!user || !(await verifyPassword(password, user.passwordHash))) {
        return undefined;
    }
    await applyConfiguredDeviceOwnership(user);
    return sessionFor(user);
}
