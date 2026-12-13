import mongoose from "mongoose";
import { DeviceModel } from "../models/device.model.js";
import {
    createGeofence,
    deleteGeofence,
    getGeofence,
    listGeofences,
    replaceGeofenceDevices,
    updateGeofence
} from "../services/geofence.service.js";
import { listGeofenceEvents } from "../services/geofence-events.service.js";
import { getDeviceAccess } from "../services/user-access.service.js";
import {
    validateGeofenceInput,
    validateGeofencePatchInput
} from "../services/geofence.validation.js";

const DEFAULT_PAGE = 1;
const DEFAULT_LIMIT = 100;
const MAX_LIMIT = 1000;

function parsePagination(query) {
    const page = query.page === undefined ? DEFAULT_PAGE : Number(query.page);
    const limit = query.limit === undefined ? DEFAULT_LIMIT : Number(query.limit);
    if (!Number.isSafeInteger(page) || page < 1 ||
        !Number.isSafeInteger(limit) || limit < 1 || limit > MAX_LIMIT) {
        return undefined;
    }
    return { page, limit };
}

function validGeofenceId(id) {
    return mongoose.Types.ObjectId.isValid(id);
}

function reportError(response, message, error) {
    console.error(message, error);
    response.status(500).json({ error: message });
}

export async function createGeofenceHandler(request, response) {
    const validationError = validateGeofenceInput(request.body);
    if (validationError) {
        response.status(400).json({ error: validationError });
        return;
    }
    try {
        const geofence = await createGeofence(request.body, request.user.id);
        response.status(201).json({ data: geofence });
    }
    catch (error) {
        reportError(response, "Failed to create geofence.", error);
    }
}

export async function listGeofencesHandler(request, response) {
    try {
        response.json({ data: await listGeofences(request.user.id) });
    }
    catch (error) {
        reportError(response, "Failed to fetch geofences.", error);
    }
}

export async function getGeofenceHandler(request, response) {
    if (!validGeofenceId(request.params.id)) {
        response.status(400).json({ error: "Invalid geofence ID." });
        return;
    }
    try {
        const geofence = await getGeofence(request.params.id, request.user.id);
        if (!geofence) {
            response.status(404).json({ error: "Geofence not found." });
            return;
        }
        response.json({ data: geofence });
    }
    catch (error) {
        reportError(response, "Failed to fetch geofence.", error);
    }
}

export async function updateGeofenceHandler(request, response) {
    if (!validGeofenceId(request.params.id)) {
        response.status(400).json({ error: "Invalid geofence ID." });
        return;
    }
    const validationError = validateGeofencePatchInput(request.body);
    if (validationError) {
        response.status(400).json({ error: validationError });
        return;
    }
    try {
        const result = await updateGeofence(
            request.params.id,
            request.body,
            request.user.id
        );
        if (!result) {
            response.status(404).json({ error: "Geofence not found." });
            return;
        }
        if (result.validationError) {
            response.status(400).json({ error: result.validationError });
            return;
        }
        response.json({ data: result });
    }
    catch (error) {
        reportError(response, "Failed to update geofence.", error);
    }
}

export async function deleteGeofenceHandler(request, response) {
    if (!validGeofenceId(request.params.id)) {
        response.status(400).json({ error: "Invalid geofence ID." });
        return;
    }
    try {
        const geofence = await deleteGeofence(request.params.id, request.user.id);
        if (!geofence) {
            response.status(404).json({ error: "Geofence not found." });
            return;
        }
        response.status(204).end();
    }
    catch (error) {
        reportError(response, "Failed to delete geofence.", error);
    }
}

export async function replaceGeofenceDevicesHandler(request, response) {
    if (!validGeofenceId(request.params.id)) {
        response.status(400).json({ error: "Invalid geofence ID." });
        return;
    }
    const { deviceIds } = request.body ?? {};
    if (!Array.isArray(deviceIds) ||
        deviceIds.some((deviceId) => typeof deviceId !== "string" || deviceId.trim() === "") ||
        new Set(deviceIds).size !== deviceIds.length) {
        response.status(400).json({ error: "deviceIds must be an array of unique non-empty device IDs." });
        return;
    }
    try {
        const result = await replaceGeofenceDevices(
            request.params.id,
            deviceIds,
            request.user.id
        );
        if (!result) {
            response.status(404).json({ error: "Geofence not found." });
            return;
        }
        if (result.missingDeviceIds) {
            response.status(400).json({
                error: "One or more devices were not found.",
                missingDeviceIds: result.missingDeviceIds
            });
            return;
        }
        response.json({ data: result.geofence });
    }
    catch (error) {
        reportError(response, "Failed to assign devices to geofence.", error);
    }
}

export async function listGeofenceEventsHandler(request, response) {
    const pagination = parsePagination(request.query);
    if (!pagination) {
        response.status(400).json({ error: "Invalid pagination." });
        return;
    }
    const { deviceId, geofenceId, from, to } = request.query;
    if (deviceId !== undefined && (typeof deviceId !== "string" || deviceId.trim() === "")) {
        response.status(400).json({ error: "Invalid device ID filter." });
        return;
    }
    if (geofenceId !== undefined &&
        (typeof geofenceId !== "string" || !validGeofenceId(geofenceId))) {
        response.status(400).json({ error: "Invalid geofence ID filter." });
        return;
    }
    let parsedFrom;
    let parsedTo;
    if (from !== undefined || to !== undefined) {
        if (typeof from !== "string" || typeof to !== "string") {
            response.status(400).json({ error: "Provide both valid from and to timestamps." });
            return;
        }
        parsedFrom = new Date(from);
        parsedTo = new Date(to);
        if (Number.isNaN(parsedFrom.getTime()) || Number.isNaN(parsedTo.getTime()) || parsedTo < parsedFrom) {
            response.status(400).json({ error: "Provide both valid from and to timestamps." });
            return;
        }
    }
    try {
        const accessibleDeviceIds = await getDeviceAccess(request.user);
        const deviceIds = accessibleDeviceIds ??
            (await DeviceModel.find({}, { _id: 1 }).lean()).map(({ _id }) => _id);
        if (deviceId !== undefined && !deviceIds.includes(deviceId)) {
            response.status(404).json({ error: "Device not found." });
            return;
        }
        const events = await listGeofenceEvents({
            deviceId,
            deviceIds,
            geofenceId,
            from: parsedFrom,
            to: parsedTo,
            ...pagination
        });
        response.json({ data: events, pagination });
    }
    catch (error) {
        reportError(response, "Failed to fetch geofence events.", error);
    }
}
