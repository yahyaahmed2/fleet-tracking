export async function fetchRoadRoute(start, end) {
    try {
        const url = `https://router.project-osrm.org/route/v1/driving/${start.lng},${start.lat};${end.lng},${end.lat}?overview=full&geometries=geojson`;
        const response = await fetch(url);
        const data = await response.json();
        if (data.routes && data.routes.length > 0) {
            return data.routes[0].geometry.coordinates.map((coord) => ({
                lat: coord[1],
                lng: coord[0],
            }));
        }
    }
    catch (error) {
        console.warn('Failed to fetch OSRM route, falling back to straight line:', error);
    }
    return [start, end];
}

export function calculateHeading(lat1, lon1, lat2, lon2) {
    const dLon = (lon2 - lon1) * (Math.PI / 180);
    const y = Math.sin(dLon) * Math.cos(lat2 * (Math.PI / 180));
    const x = Math.cos(lat1 * (Math.PI / 180)) * Math.sin(lat2 * (Math.PI / 180)) -
        Math.sin(lat1 * (Math.PI / 180)) * Math.cos(lat2 * (Math.PI / 180)) * Math.cos(dLon);
    let brng = Math.atan2(y, x) * (180 / Math.PI);
    brng = (brng + 360) % 360;
    return Math.round(brng);
}

export function calculateDistanceMeters(start, end) {
    const radians = (degrees) => degrees * (Math.PI / 180);
    const lat1 = radians(start.lat);
    const lat2 = radians(end.lat);
    const latDistance = lat2 - lat1;
    const lngDistance = radians(end.lng - start.lng);
    const haversine = Math.sin(latDistance / 2) ** 2 +
        Math.cos(lat1) * Math.cos(lat2) * Math.sin(lngDistance / 2) ** 2;
    return 6_371_000 * 2 * Math.atan2(Math.sqrt(haversine), Math.sqrt(1 - haversine));
}

export function advanceAlongRoute(device, distanceMeters) {
    while (distanceMeters > 0 && device.route.length > 1) {
        let nextIndex = device.routeIndex + device.direction;
        if (nextIndex < 0 || nextIndex >= device.route.length) {
            device.direction *= -1;
            nextIndex = device.routeIndex + device.direction;
        }
        const segmentLength = calculateDistanceMeters(device.route[device.routeIndex], device.route[nextIndex]);
        if (segmentLength === 0) {
            device.routeIndex = nextIndex;
        }
        else {
            const remainingDistance = segmentLength - device.distanceIntoSegment;
            if (distanceMeters < remainingDistance) {
                device.distanceIntoSegment += distanceMeters;
                return;
            }
            distanceMeters -= remainingDistance;
            device.routeIndex = nextIndex;
            device.distanceIntoSegment = 0;
        }
        if (device.routeIndex === device.route.length - 1 || device.routeIndex === 0) {
            device.direction *= -1;
        }
    }
}

export function getRoutePosition(device) {
    const start = device.route[device.routeIndex];
    const end = device.route[device.routeIndex + device.direction];
    const segmentLength = calculateDistanceMeters(start, end);
    const progress = segmentLength === 0 ? 0 : device.distanceIntoSegment / segmentLength;
    return {
        lat: start.lat + (end.lat - start.lat) * progress,
        lng: start.lng + (end.lng - start.lng) * progress,
        heading: calculateHeading(start.lat, start.lng, end.lat, end.lng),
    };
}