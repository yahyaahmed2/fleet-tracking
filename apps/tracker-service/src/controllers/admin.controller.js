import { DeviceModel } from "../models/device.model.js";
import { UserModel } from "../models/user.model.js";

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
        const users = await UserModel.find(
            { role: "user" },
            { _id: 1, email: 1, role: 1, createdAt: 1 }
        ).lean();
        response.json({ data: users });
    } catch (error) {
        console.error("Failed to fetch users:", error);
        response.status(500).json({ error: "Failed to fetch users." });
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
