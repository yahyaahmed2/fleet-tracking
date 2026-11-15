const EARTH_RADIUS_METERS = 6_371_000;

export function isPointInCircle(point, center, radiusMeters) {
    const lat1 = point.lat * Math.PI / 180;
    const lat2 = center.lat * Math.PI / 180;
    const deltaLat = lat2 - lat1;
    const deltaLng = (center.lng - point.lng) * Math.PI / 180;
    const haversine = Math.min(1, Math.sin(deltaLat / 2) ** 2 +
        Math.cos(lat1) * Math.cos(lat2) * Math.sin(deltaLng / 2) ** 2);
    const distanceMeters = 2 * EARTH_RADIUS_METERS *
        Math.atan2(Math.sqrt(haversine), Math.sqrt(1 - haversine));
    return distanceMeters <= radiusMeters;
}

function isPointOnSegment(point, start, end) {
    const cross = (point.lat - start[1]) * (end[0] - start[0]) -
        (point.lng - start[0]) * (end[1] - start[1]);
    if (Math.abs(cross) > 1e-10) {
        return false;
    }
    return point.lng >= Math.min(start[0], end[0]) - 1e-10 &&
        point.lng <= Math.max(start[0], end[0]) + 1e-10 &&
        point.lat >= Math.min(start[1], end[1]) - 1e-10 &&
        point.lat <= Math.max(start[1], end[1]) + 1e-10;
}

export function isPointInPolygon(point, coordinates) {
    let inside = false;
    for (let index = 0, previous = coordinates.length - 1; index < coordinates.length; previous = index, index += 1) {
        const start = coordinates[previous];
        const end = coordinates[index];
        if (isPointOnSegment(point, start, end)) {
            return true;
        }
        const crossesLatitude = (start[1] > point.lat) !== (end[1] > point.lat);
        const crossingLng = (end[0] - start[0]) * (point.lat - start[1]) /
            (end[1] - start[1]) + start[0];
        if (crossesLatitude && point.lng < crossingLng) {
            inside = !inside;
        }
    }
    return inside;
}

export function isPointInsideGeofence(point, geofence) {
    if (geofence.type === "circle") {
        return isPointInCircle(point, geofence.center, geofence.radiusMeters);
    }
    return isPointInPolygon(point, geofence.coordinates);
}
