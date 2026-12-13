export function validateGeofenceInput(input) {
    if (!input || typeof input !== "object" || Array.isArray(input)) {
        return "Geofence body must be an object.";
    }
    const allowedKeys = new Set(["name", "type", "center", "radiusMeters", "coordinates", "active"]);
    if (Object.keys(input).some((key) => !allowedKeys.has(key))) {
        return "Geofence contains an unsupported field.";
    }
    if (typeof input.name !== "string" || input.name.trim().length === 0) {
        return "Geofence name is required.";
    }
    if (input.type !== "circle" && input.type !== "polygon") {
        return "Geofence type must be circle or polygon.";
    }
    if (input.active !== undefined && typeof input.active !== "boolean") {
        return "Geofence active must be a boolean.";
    }
    if (input.type === "circle") {
        if (!input.center || !Number.isFinite(input.center.lat) || input.center.lat < -90 || input.center.lat > 90 ||
            !Number.isFinite(input.center.lng) || input.center.lng < -180 || input.center.lng > 180) {
            return "Circle center must contain valid latitude and longitude values.";
        }
        if (!Number.isFinite(input.radiusMeters) || input.radiusMeters <= 0) {
            return "Circle radiusMeters must be a positive number.";
        }
        if (input.coordinates !== undefined) {
            return "Circle geofences cannot include polygon coordinates.";
        }
    }
    else {
        if (!Array.isArray(input.coordinates) || input.coordinates.length < 3 ||
            input.coordinates.some((coordinate) =>
                !Array.isArray(coordinate) || coordinate.length !== 2 ||
                !Number.isFinite(coordinate[0]) || coordinate[0] < -180 || coordinate[0] > 180 ||
                !Number.isFinite(coordinate[1]) || coordinate[1] < -90 || coordinate[1] > 90)) {
            return "Polygon coordinates must contain at least three [longitude, latitude] positions.";
        }
        if (input.center !== undefined || input.radiusMeters !== undefined) {
            return "Polygon geofences cannot include circle center or radius.";
        }
    }
    return undefined;
}

export function validateGeofencePatchInput(input) {
    if (!input || typeof input !== "object" || Array.isArray(input)) {
        return "Geofence body must be an object.";
    }
    const allowedKeys = new Set(["name", "type", "center", "radiusMeters", "coordinates", "active"]);
    const keys = Object.keys(input);
    if (keys.length === 0 || keys.some((key) => !allowedKeys.has(key))) {
        return "Geofence update must contain supported fields.";
    }
    if (input.name !== undefined && (typeof input.name !== "string" || input.name.trim().length === 0)) {
        return "Geofence name must be a non-empty string.";
    }
    if (input.type !== undefined && input.type !== "circle" && input.type !== "polygon") {
        return "Geofence type must be circle or polygon.";
    }
    if (input.active !== undefined && typeof input.active !== "boolean") {
        return "Geofence active must be a boolean.";
    }
    if (input.center !== undefined &&
        (!input.center || typeof input.center !== "object" || Array.isArray(input.center) ||
            Object.keys(input.center).some((key) => key !== "lat" && key !== "lng") ||
            (input.center.lat !== undefined && (!Number.isFinite(input.center.lat) || input.center.lat < -90 || input.center.lat > 90)) ||
            (input.center.lng !== undefined && (!Number.isFinite(input.center.lng) || input.center.lng < -180 || input.center.lng > 180)))) {
        return "Circle center must contain valid latitude and longitude values.";
    }
    if (input.radiusMeters !== undefined && (!Number.isFinite(input.radiusMeters) || input.radiusMeters <= 0)) {
        return "Circle radiusMeters must be a positive number.";
    }
    if (input.coordinates !== undefined &&
        (!Array.isArray(input.coordinates) || input.coordinates.length < 3 ||
            input.coordinates.some((coordinate) =>
                !Array.isArray(coordinate) || coordinate.length !== 2 ||
                !Number.isFinite(coordinate[0]) || coordinate[0] < -180 || coordinate[0] > 180 ||
                !Number.isFinite(coordinate[1]) || coordinate[1] < -90 || coordinate[1] > 90))) {
        return "Polygon coordinates must contain at least three [longitude, latitude] positions.";
    }
    return undefined;
}
