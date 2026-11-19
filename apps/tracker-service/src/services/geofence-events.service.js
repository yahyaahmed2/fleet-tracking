import { GeofenceEventModel } from "../models/geofence-event.model.js";

export async function listGeofenceEvents({ deviceId, deviceIds, geofenceId, from, to, page, limit }) {
    const filter = {};
    if (deviceId) {
        filter.deviceId = deviceId;
    } else {
        filter.deviceId = { $in: deviceIds };
    }
    if (geofenceId) {
        filter.geofenceId = geofenceId;
    }
    if (from || to) {
        filter.occurredAt = {};
        if (from) {
            filter.occurredAt.$gte = from;
        }
        if (to) {
            filter.occurredAt.$lte = to;
        }
    }
    return GeofenceEventModel.find(filter)
        .sort({ occurredAt: -1, _id: -1 })
        .skip((page - 1) * limit)
        .limit(limit)
        .lean();
}
