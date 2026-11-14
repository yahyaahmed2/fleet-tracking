import { randomUUID } from 'crypto';
import { advanceAlongRoute, getRoutePosition } from '../services/route.service.js';

export function createSimulatedDevice(config, route, now) {
    return {
        id: config.id,
        imei: config.imei,
        route,
        routeIndex: 0,
        distanceIntoSegment: 0,
        direction: 1,
        cruiseSpeed: config.speed,
        targetSpeed: config.speed,
        speed: 0,
        nextSpeedChangeAt: now + (10 + Math.random() * 15) * 1000,
        stopUntil: 0,
        nextStopAt: now + (20 + Math.random() * 40) * 1000,
        stopIgnitionOff: false,
        ignition: true,
        battery: config.battery,
    };
}

function updateDevice(device, now, elapsedSeconds) {
    if (now >= device.nextStopAt && now >= device.stopUntil) {
        const stopDurationSeconds = 8 + Math.random() * 10;
        device.stopUntil = now + stopDurationSeconds * 1000;
        device.stopIgnitionOff = stopDurationSeconds >= 12 && Math.random() < 0.6;
        device.nextStopAt = device.stopUntil + (25 + Math.random() * 65) * 1000;
    }
    if (now >= device.nextSpeedChangeAt) {
        device.targetSpeed = Math.min(device.cruiseSpeed * 1.15, Math.max(device.cruiseSpeed * 0.75, device.cruiseSpeed + (Math.random() * 12 - 6)));
        device.nextSpeedChangeAt = now + (10 + Math.random() * 15) * 1000;
    }
    const stopped = now < device.stopUntil;
    const targetSpeed = stopped ? 0 : device.targetSpeed;
    const previousSpeed = device.speed;
    const speedChangeRate = targetSpeed > previousSpeed ? 3.5 : 7;
    const maxSpeedChange = speedChangeRate * elapsedSeconds;
    const speedDifference = targetSpeed - previousSpeed;
    device.speed = previousSpeed + Math.sign(speedDifference) * Math.min(Math.abs(speedDifference), maxSpeedChange);
    device.ignition = !(stopped && device.stopIgnitionOff && device.speed <= 1);
    const distanceMeters = ((previousSpeed + device.speed) / 2) * elapsedSeconds / 3.6;
    advanceAlongRoute(device, distanceMeters);
    const batteryDrain = elapsedSeconds * (device.ignition ? 0.00008 : 0.00002) +
        (distanceMeters / 1000) * 0.004;
    device.battery = Math.max(0, device.battery - batteryDrain);
}

export function createTelemetryBatch(devices, now, elapsedSeconds) {
    return devices.map((device) => {
        updateDevice(device, now, elapsedSeconds);
        const position = getRoutePosition(device);
        const payload = {
            messageId: randomUUID(),
            deviceId: device.id,
            imei: device.imei,
            recordedAt: new Date(now).toISOString(),
            lat: Number(position.lat.toFixed(5)),
            lng: Number(position.lng.toFixed(5)),
            speed: Number(device.speed.toFixed(1)),
            heading: position.heading,
            ignition: device.ignition,
            battery: Number(device.battery.toFixed(1)),
        };
        return Buffer.from(JSON.stringify(payload));
    });
}
