import { DeviceModel } from "../models/device.model.js";

export async function getDevices(ownerId) {
    return DeviceModel.find({ ownerId }, { name: 1, lastPosition: 1, lastSeenAt: 1 })
        .sort({ _id: 1 })
        .lean();
}
