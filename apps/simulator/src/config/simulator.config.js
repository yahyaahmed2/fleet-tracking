export const RABBITMQ_URL = process.env.RABBITMQ_URL ?? 'amqp://localhost:5672';
export const TRACKER_SERVICE_URL = process.env.TRACKER_SERVICE_URL ?? 'http://localhost:3001';
export const SIMULATOR_SERVICE_TOKEN = process.env.SIMULATOR_SERVICE_TOKEN;
export const QUEUE_NAME = 'telemetry_queue';
export const DEVICE_SYNC_SCHEDULE = '*/1 * * * *';
export const deviceConfigs = [
    { id: 'TRK-0001', imei: '356938035643809', start: { lat: 30.0444, lng: 31.2357 }, end: { lat: 30.0750, lng: 31.2620 }, speed: 40, battery: 92 },
    { id: 'TRK-0002', imei: '356938035643810', start: { lat: 30.0281, lng: 31.2245 }, end: { lat: 30.0150, lng: 31.2100 }, speed: 45, battery: 88 },
    { id: 'TRK-0003', imei: '356938035643811', start: { lat: 30.0500, lng: 31.2400 }, end: { lat: 30.0300, lng: 31.2600 }, speed: 35, battery: 95 },
    { id: 'TRK-0004', imei: '356938035643812', start: { lat: 30.0600, lng: 31.2500 }, end: { lat: 30.0700, lng: 31.2900 }, speed: 50, battery: 79 },
    { id: 'TRK-0005', imei: '356938035643813', start: { lat: 28.1720, lng: 30.9014 }, end: { lat: 28.2100, lng: 30.9400 }, speed: 55, battery: 91 },
];
