import { DeviceModel } from "../models/device.model.js";
import { RoleModel } from "../models/role.model.js";

export async function getDeviceAccess(user) {
    if (user.role === "admin" || user.role === "user") {
        return undefined;
    }
    const [roles, ownedDevices] = await Promise.all([
        RoleModel.find(
            {
                users: user.id,
                name: { $nin: ["admin", "user"] }
            },
            { devices: 1 }
        ).lean(),
        DeviceModel.find(
            { ownerId: user.id, deletedAt: { $exists: false } },
            { _id: 1 }
        ).lean()
    ]);
    return [...new Set([
        ...roles.flatMap((role) => role.devices ?? []),
        ...ownedDevices.map((device) => device._id)
    ])];
}
