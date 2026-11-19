import { DeviceModel } from "../models/device.model.js";
import { GeofenceModel } from "../models/geofence.model.js";
import { GeofenceStateModel } from "../models/geofence-state.model.js";
import { validateGeofenceInput } from "./geofence.validation.js";

function toGeofenceFields(input) {
    const fields = {
        name: input.name.trim(),
        type: input.type,
        active: input.active ?? true
    };
    if (input.type === "circle") {
        fields.center = input.center;
        fields.radiusMeters = input.radiusMeters;
    }
    else {
        fields.coordinates = input.coordinates;
    }
    return fields;
}

export async function createGeofence(input, ownerId) {
    return GeofenceModel.create({ ...toGeofenceFields(input), ownerId });
}

export async function listGeofences(ownerId) {
    return GeofenceModel.find({ ownerId }).sort({ createdAt: -1 }).lean();
}

export async function getGeofence(id, ownerId) {
    return GeofenceModel.findOne({ _id: id, ownerId }).lean();
}

export async function updateGeofence(id, input, ownerId) {
    const existing = await GeofenceModel.findOne({ _id: id, ownerId }).lean();
    if (!existing) {
        return null;
    }
    const merged = {
        name: input.name ?? existing.name,
        type: input.type ?? existing.type,
        active: input.active ?? existing.active
    };
    if (merged.type === "circle") {
        merged.center = input.center ?? existing.center;
        merged.radiusMeters = input.radiusMeters ?? existing.radiusMeters;
        if (input.coordinates !== undefined) {
            return { validationError: "Circle geofences cannot include polygon coordinates." };
        }
    }
    else {
        merged.coordinates = input.coordinates ?? existing.coordinates;
        if (input.center !== undefined || input.radiusMeters !== undefined) {
            return { validationError: "Polygon geofences cannot include circle center or radius." };
        }
    }
    const validationError = validateGeofenceInput(merged);
    if (validationError) {
        return { validationError };
    }
    const fields = toGeofenceFields(merged);
    const unset = merged.type === "circle"
        ? { coordinates: 1 }
        : { center: 1, radiusMeters: 1 };
    return GeofenceModel.findOneAndUpdate(
        { _id: id, ownerId },
        { $set: fields, $unset: unset },
        { new: true, runValidators: true }
    ).lean();
}

export async function deleteGeofence(id, ownerId) {
    const deleted = await GeofenceModel.findOneAndDelete({ _id: id, ownerId }).lean();
    if (deleted) {
        await GeofenceStateModel.deleteMany({ geofenceId: deleted._id });
    }
    return deleted;
}

export async function replaceGeofenceDevices(id, deviceIds, ownerId) {
    const geofence = await GeofenceModel.findOne({ _id: id, ownerId }).lean();
    if (!geofence) {
        return null;
    }
    const existingDevices = await DeviceModel.find(
        { _id: { $in: deviceIds }, ownerId },
        { _id: 1 }
    ).lean();
    const existingIds = new Set(existingDevices.map(({ _id }) => _id));
    const missingDeviceIds = deviceIds.filter((deviceId) => !existingIds.has(deviceId));
    if (missingDeviceIds.length > 0) {
        return { missingDeviceIds };
    }
    const updated = await GeofenceModel.findOneAndUpdate(
        { _id: id, ownerId },
        { $set: { deviceIds } },
        { new: true, runValidators: true }
    ).lean();
    await GeofenceStateModel.deleteMany({
        geofenceId: geofence._id,
        deviceId: { $nin: deviceIds }
    });
    return { geofence: updated };
}
