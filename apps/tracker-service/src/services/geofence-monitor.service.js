import { GeofenceEventModel } from "../models/geofence-event.model.js";
import { GeofenceModel } from "../models/geofence.model.js";
import { GeofenceStateModel } from "../models/geofence-state.model.js";
import { DeviceModel } from "../models/device.model.js";
import { isPointInsideGeofence } from "./geofence.geometry.js";

function isDuplicateKeyError(error) {
    return typeof error === "object" && error !== null && error.code === 11000;
}

async function savePendingEvent(state) {
    const pending = state.pendingEvent;
    if (!pending?.messageId) {
        return undefined;
    }
    const event = {
        messageId: pending.messageId,
        deviceId: state.deviceId,
        geofenceId: state.geofenceId,
        geofenceName: pending.geofenceName,
        type: pending.type,
        lat: pending.lat,
        lng: pending.lng,
        occurredAt: pending.occurredAt
    };
    try {
        await GeofenceEventModel.create(event);
    }
    catch (error) {
        if (!isDuplicateKeyError(error)) {
            throw error;
        }
    }
    const cleared = await GeofenceStateModel.updateOne(
        { _id: state._id, "pendingEvent.messageId": pending.messageId },
        { $unset: { pendingEvent: 1 } }
    );
    if (cleared.matchedCount === 0) {
        return undefined;
    }
    return event;
}

async function initializeDeviceState(deviceId, geofence, isInside, telemetry) {
    try {
        return await GeofenceStateModel.create({
            deviceId,
            geofenceId: geofence._id,
            inside: isInside,
            lastTelemetryAt: new Date(telemetry.recordedAt),
            lastMessageId: telemetry.messageId
        });
    }
    catch (error) {
        if (!isDuplicateKeyError(error)) {
            throw error;
        }
        return GeofenceStateModel.findOne({ deviceId, geofenceId: geofence._id });
    }
}

export async function evaluateGeofences(telemetry) {
    const device = await DeviceModel.findById(telemetry.deviceId, { ownerId: 1 }).lean();
    if (!device?.ownerId) {
        return [];
    }
    const geofences = await GeofenceModel.find({
        ownerId: device.ownerId,
        active: true,
        deviceIds: telemetry.deviceId
    }).lean();
    const recordedAt = new Date(telemetry.recordedAt);
    const point = { lat: telemetry.lat, lng: telemetry.lng };
    const events = [];
    for (const geofence of geofences) {
        let state = await GeofenceStateModel.findOne({
            deviceId: telemetry.deviceId,
            geofenceId: geofence._id
        });
        const inside = isPointInsideGeofence(point, geofence);
        if (!state) {
            state = await initializeDeviceState(telemetry.deviceId, geofence, inside, telemetry);
            if (!state) {
                continue;
            }
        }
        const pendingEvent = await savePendingEvent(state);
        if (pendingEvent) {
            events.push(pendingEvent);
        }
        if (recordedAt <= state.lastTelemetryAt) {
            continue;
        }

        const nextValues = {
            inside,
            lastTelemetryAt: recordedAt,
            lastMessageId: telemetry.messageId
        };
        if (inside !== state.inside) {
            nextValues.pendingEvent = {
                messageId: telemetry.messageId,
                geofenceName: geofence.name,
                type: inside ? "enter" : "leave",
                lat: telemetry.lat,
                lng: telemetry.lng,
                occurredAt: recordedAt
            };
        }
        const updated = await GeofenceStateModel.findOneAndUpdate(
            {
                _id: state._id,
                lastTelemetryAt: state.lastTelemetryAt,
                lastMessageId: state.lastMessageId
            },
            { $set: nextValues },
            { new: true }
        );
        if (!updated) {
            continue;
        }
        const createdEvent = await savePendingEvent(updated);
        if (createdEvent) {
            events.push(createdEvent);
        }
    }
    return events;
}
