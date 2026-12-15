import {
    SIMULATOR_SERVICE_TOKEN,
    TRACKER_SERVICE_URL
} from '../config/simulator.config.js';

const SIMULATOR_DEVICES_PATH = '/internal/simulator/devices';
const REQUEST_TIMEOUT_MS = 10_000;

export async function fetchTrackerDevices({
    fetchImpl = fetch,
    trackerServiceUrl = TRACKER_SERVICE_URL,
    serviceToken = SIMULATOR_SERVICE_TOKEN
} = {}) {
    if (typeof serviceToken !== 'string' || serviceToken.length < 32) {
        throw new Error('SIMULATOR_SERVICE_TOKEN must contain at least 32 characters.');
    }

    const endpoint = new URL(SIMULATOR_DEVICES_PATH, trackerServiceUrl);
    const response = await fetchImpl(endpoint, {
        headers: { authorization: `Bearer ${serviceToken}` },
        signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS)
    });
    if (!response.ok) {
        throw new Error(`Tracker device request failed with status ${response.status}.`);
    }

    const payload = await response.json();
    if (!Array.isArray(payload?.data)) {
        throw new Error('Tracker returned an invalid device list.');
    }

    return payload.data.map((device) => {
        if (
            typeof device?.id !== 'string' ||
            device.id.trim() === '' ||
            typeof device.imei !== 'string' ||
            device.imei.trim() === ''
        ) {
            throw new Error('Tracker returned a device with invalid identity fields.');
        }
        if (device.simulationRoute) {
            const { start, end } = device.simulationRoute;
            const isCoordinate = (value, min, max) =>
                typeof value === 'number' && Number.isFinite(value) && value >= min && value <= max;
            if (
                !isCoordinate(start?.lat, -90, 90) ||
                !isCoordinate(start?.lng, -180, 180) ||
                !isCoordinate(end?.lat, -90, 90) ||
                !isCoordinate(end?.lng, -180, 180)
            ) {
                throw new Error('Tracker returned a device with an invalid simulation route.');
            }
            return { id: device.id, imei: device.imei, simulationRoute: { start, end } };
        }
        return { id: device.id, imei: device.imei };
    });
}
