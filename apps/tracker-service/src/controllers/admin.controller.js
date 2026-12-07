import { DeviceModel } from "../models/device.model.js";
import { UserModel } from "../models/user.model.js";
import { getRoleByName } from "../models/role.model.js";
import { hashPassword } from "../services/auth.service.js";

function isValidUserId(userId) {
    return typeof userId === "string" && /^[\da-f]{24}$/i.test(userId);
}

async function findUser(userId, response) {
    if (!isValidUserId(userId)) {
        response.status(400).json({ error: "Invalid user ID." });
        return undefined;
    }
    const user = await UserModel.findById(userId, { _id: 1 }).lean();
    if (!user) {
        response.status(404).json({ error: "User not found." });
        return undefined;
    }
    return user;
}

export async function getUsersHandler(_request, response) {
    try {
        const userRole = await getRoleByName("user");
        if (!userRole) {
            response.status(500).json({ error: "The user role is not configured." });
            return;
        }
        const users = await UserModel.find(
            { role: userRole._id },
            { _id: 1, email: 1, role: 1, createdAt: 1 }
        ).populate({ path: "role", select: "name" }).lean();
        response.json({
            data: users.map((user) => ({
                ...user,
                role: typeof user.role === "object" && user.role !== null
                    ? user.role.name
                    : "user"
            }))
        });
    } catch (error) {
        console.error("Failed to fetch users:", error);
        response.status(500).json({ error: "Failed to fetch users." });
    }
}


export async function addUserHandler(request, response) {
    const email = typeof request.body?.email === "string"
        ? request.body.email.trim().toLowerCase()
        : "";
    const password = request.body?.password;
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) ||
        typeof password !== "string" ||
        password.length < 8 ||
        password.length > 256) {
        response.status(400).json({
            error: "Provide a valid email and a password between 8 and 256 characters."
        });
        return;
    }

    try {
        const userRole = await getRoleByName("user");
        if (!userRole) {
            response.status(500).json({ error: "The user role is not configured." });
            return;
        }
        const user = await UserModel.create({
            email,
            passwordHash: await hashPassword(password),
            role: userRole._id
        });
        response.status(201).json({
            data: {
                _id: user._id.toString(),
                email: user.email,
                role: "user",
                createdAt: user.createdAt
            }
        });
    } catch (error) {
        if (error?.code === 11000) {
            response.status(409).json({ error: "An account with this email already exists." });
            return;
        }
        console.error("Failed to add user:", error);
        response.status(500).json({ error: "Failed to add user." });
    }
}

export async function assignDeviceToUserHandler(request, response) {
    try {
        const user = await findUser(request.params.userId, response);
        if (!user) {
            return;
        }
        const result = await DeviceModel.updateOne(
            { _id: request.params.deviceId },
            { $set: { ownerId: user._id } }
        );
        if (result.matchedCount === 0) {
            response.status(404).json({ error: "Device not found." });
            return;
        }
        response.json({
            data: { userId: user._id.toString(), deviceId: request.params.deviceId }
        });
    } catch (error) {
        console.error("Failed to assign device to user:", error);
        response.status(500).json({ error: "Failed to assign device to user." });
    }
}

export async function unassignDeviceFromUserHandler(request, response) {
    try {
        const user = await findUser(request.params.userId, response);
        if (!user) {
            return;
        }
        const result = await DeviceModel.updateOne(
            { _id: request.params.deviceId, ownerId: user._id },
            { $unset: { ownerId: 1 } }
        );
        if (result.matchedCount === 0) {
            response.status(404).json({ error: "Device assignment not found." });
            return;
        }
        response.json({
            data: { userId: user._id.toString(), deviceId: request.params.deviceId }
        });
    } catch (error) {
        console.error("Failed to unassign device from user:", error);
        response.status(500).json({ error: "Failed to unassign device from user." });
    }
}
