import { DeviceModel } from "../models/device.model.js";

export async function getDevices() {
    return DeviceModel.find({}, { name: 1, lastPosition: 1, lastSeenAt: 1 })
        .sort({ _id: 1 })
        .lean();
}
