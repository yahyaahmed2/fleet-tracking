import { DeviceModel } from "../models/device.model.js";
import RoleModel from "../models/role.model.js";

export async function getDeviceAccessFilter(user) {
    if (user.role === "admin") {
        return {};
    }

    const roles = await RoleModel.find(
        {
            users: user.id,
            name: { $nin: ["admin", "user"] }
        },
        { devices: 1 }
    ).lean();
    const roleDevices = roles.flatMap((role) => role.devices ?? []);

    return { _id: { $in: roleDevices } };
}

export async function getDevices(accessFilter) {
    return DeviceModel.find(accessFilter, {
        name: 1,
        lastPosition: 1,
        lastSeenAt: 1
    })
        .sort({ _id: 1 })
        .lean();
}
