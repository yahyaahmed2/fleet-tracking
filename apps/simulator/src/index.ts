import amqp from 'amqplib';
import { randomUUID } from 'crypto';

const RABBITMQ_URL = process.env.RABBITMQ_URL ?? 'amqp://localhost:5672';
const QUEUE_NAME = 'telemetry_queue';

interface Waypoint {
  lat: number;
  lng: number;
}

interface SimulatedDevice {
  id: string;
  imei: string;
  route: Waypoint[];
  routeIndex: number;
  distanceIntoSegment: number;
  direction: number; // 1 for forward, -1 for return trip
  cruiseSpeed: number;
  targetSpeed: number;
  speed: number;
  nextSpeedChangeAt: number;
  stopUntil: number;
  nextStopAt: number;
  stopIgnitionOff: boolean;
  ignition: boolean;
  battery: number;
}

// Define start and end points for real road routing
const deviceConfigs = [
  { id: 'TRK-0001', imei: '356938035643809', start: { lat: 30.0444, lng: 31.2357 }, end: { lat: 30.0750, lng: 31.2620 }, speed: 40, battery: 92 },
  { id: 'TRK-0002', imei: '356938035643810', start: { lat: 30.0281, lng: 31.2245 }, end: { lat: 30.0150, lng: 31.2100 }, speed: 45, battery: 88 },
  { id: 'TRK-0003', imei: '356938035643811', start: { lat: 30.0500, lng: 31.2400 }, end: { lat: 30.0300, lng: 31.2600 }, speed: 35, battery: 95 },
  { id: 'TRK-0004', imei: '356938035643812', start: { lat: 30.0600, lng: 31.2500 }, end: { lat: 30.0700, lng: 31.2900 }, speed: 50, battery: 79 },
  { id: 'TRK-0005', imei: '356938035643813', start: { lat: 28.1720, lng: 30.9014 }, end: { lat: 28.2100, lng: 30.9400 }, speed: 55, battery: 91 },
];

// Fetch real road geometry from OSRM public routing engine
async function fetchRoadRoute(start: Waypoint, end: Waypoint): Promise<Waypoint[]> {
  try {
    const url = `https://router.project-osrm.org/route/v1/driving/${start.lng},${start.lat};${end.lng},${end.lat}?overview=full&geometries=geojson`;
    const response = await fetch(url);
    const data: any = await response.json();

    if (data.routes && data.routes.length > 0) {
      // OSRM returns coordinates as [lng, lat]
      return data.routes[0].geometry.coordinates.map((coord: [number, number]) => ({
        lat: coord[1],
        lng: coord[0],
      }));
    }
  } catch (error) {
    console.warn('Failed to fetch OSRM route, falling back to straight line:', error);
  }

  // Fallback if network fails
  return [start, end];
}

function calculateHeading(lat1: number, lon1: number, lat2: number, lon2: number): number {
  const dLon = (lon2 - lon1) * (Math.PI / 180);
  const y = Math.sin(dLon) * Math.cos(lat2 * (Math.PI / 180));
  const x =
    Math.cos(lat1 * (Math.PI / 180)) * Math.sin(lat2 * (Math.PI / 180)) -
    Math.sin(lat1 * (Math.PI / 180)) * Math.cos(lat2 * (Math.PI / 180)) * Math.cos(dLon);
  let brng = Math.atan2(y, x) * (180 / Math.PI);
  brng = (brng + 360) % 360;
  return Math.round(brng);
}

function calculateDistanceMeters(start: Waypoint, end: Waypoint): number {
  const radians = (degrees: number) => degrees * (Math.PI / 180);
  const lat1 = radians(start.lat);
  const lat2 = radians(end.lat);
  const latDistance = lat2 - lat1;
  const lngDistance = radians(end.lng - start.lng);
  const haversine =
    Math.sin(latDistance / 2) ** 2 +
    Math.cos(lat1) * Math.cos(lat2) * Math.sin(lngDistance / 2) ** 2;

  return 6_371_000 * 2 * Math.atan2(Math.sqrt(haversine), Math.sqrt(1 - haversine));
}

function advanceAlongRoute(device: SimulatedDevice, distanceMeters: number) {
  while (distanceMeters > 0 && device.route.length > 1) {
    let nextIndex = device.routeIndex + device.direction;
    if (nextIndex < 0 || nextIndex >= device.route.length) {
      device.direction *= -1;
      nextIndex = device.routeIndex + device.direction;
    }

    const segmentLength = calculateDistanceMeters(
      device.route[device.routeIndex],
      device.route[nextIndex],
    );

    if (segmentLength === 0) {
      device.routeIndex = nextIndex;
    } else {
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

function getRoutePosition(device: SimulatedDevice) {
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

function updateDevice(device: SimulatedDevice, now: number, elapsedSeconds: number) {
  if (now >= device.nextStopAt && now >= device.stopUntil) {
    const stopDurationSeconds = 8 + Math.random() * 10;
    device.stopUntil = now + stopDurationSeconds * 1000;
    device.stopIgnitionOff = stopDurationSeconds >= 12 && Math.random() < 0.6;
    device.nextStopAt = device.stopUntil + (25 + Math.random() * 65) * 1000;
  }

  if (now >= device.nextSpeedChangeAt) {
    device.targetSpeed = Math.min(
      device.cruiseSpeed * 1.15,
      Math.max(device.cruiseSpeed * 0.75, device.cruiseSpeed + (Math.random() * 12 - 6)),
    );
    device.nextSpeedChangeAt = now + (10 + Math.random() * 15) * 1000;
  }

  const stopped = now < device.stopUntil;
  const targetSpeed = stopped ? 0 : device.targetSpeed;
  const previousSpeed = device.speed;
  const speedChangeRate = targetSpeed > previousSpeed ? 3.5 : 7;
  const maxSpeedChange = speedChangeRate * elapsedSeconds;
  const speedDifference = targetSpeed - previousSpeed;
  device.speed = previousSpeed + Math.sign(speedDifference) * Math.min(
    Math.abs(speedDifference),
    maxSpeedChange,
  );
  device.ignition = !(stopped && device.stopIgnitionOff && device.speed <= 1);

  const distanceMeters = ((previousSpeed + device.speed) / 2) * elapsedSeconds / 3.6;
  advanceAlongRoute(device, distanceMeters);

  const batteryDrain =
    elapsedSeconds * (device.ignition ? 0.00008 : 0.00002) +
    (distanceMeters / 1000) * 0.004;
  device.battery = Math.max(0, device.battery - batteryDrain);
}

function createTelemetryBatch(
  devices: SimulatedDevice[],
  now: number,
  elapsedSeconds: number,
): Buffer[] {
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

let channel: amqp.ConfirmChannel | null = null;
let reconnectTimer: NodeJS.Timeout | undefined;

function scheduleRabbitMQReconnect() {
  if (reconnectTimer) return;

  console.log('Reconnecting to RabbitMQ in 5s...');
  reconnectTimer = setTimeout(() => {
    reconnectTimer = undefined;
    void connectRabbitMQ();
  }, 5000);
}

async function connectRabbitMQ() {
  try {
    const connection = await amqp.connect(RABBITMQ_URL);
    const newChannel = await connection.createConfirmChannel();
    await newChannel.assertQueue(QUEUE_NAME, { durable: true });
    channel = newChannel;

    const handleClose = () => {
      if (channel !== newChannel) return;

      channel = null;
      scheduleRabbitMQReconnect();
    };

    connection.on('close', handleClose);
    newChannel.on('close', handleClose);
    connection.on('error', (error) => console.error('RabbitMQ connection error:', error));
    console.log('Connected to RabbitMQ');
  } catch (error) {
    console.error('Failed to connect to RabbitMQ:', error);
    scheduleRabbitMQReconnect();
  }
}

async function startSimulator() {
  try {

    console.log('Fetching real road routes from OSRM...');

    // Initialize devices by fetching real road paths
    const devices: SimulatedDevice[] = await Promise.all(
      deviceConfigs.map(async (config) => {
        const forwardRoute = await fetchRoadRoute(config.start, config.end);
        const now = Date.now();
        return {
          id: config.id,
          imei: config.imei,
          route: forwardRoute,
          routeIndex: 0,
          distanceIntoSegment: 0,
          direction: 1, // 1 = A to B, -1 = B to A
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
      })
    );

    console.log('Real road routes loaded! Publishing telemetry every 2s...');
    await connectRabbitMQ();

    let publishing = false;
    let pendingBatch: Buffer[] | undefined;
    let lastSimulationUpdate = Date.now();
    setInterval(async () => {
      // Keep a single batch in flight so slow confirms cannot pile up unbounded
      // telemetry batches in memory.
      if (publishing) return;
      const activeChannel = channel;
      if (!activeChannel) return;
      publishing = true;

      try {
        if (!pendingBatch) {
          const now = Date.now();
          const elapsedSeconds = (now - lastSimulationUpdate) / 1000;
          pendingBatch = createTelemetryBatch(devices, now, elapsedSeconds);
          lastSimulationUpdate = now;
        }

        for (const message of pendingBatch) {
          activeChannel.sendToQueue(QUEUE_NAME, message, { persistent: true });
        }

        await activeChannel.waitForConfirms();
        pendingBatch = undefined;
      } catch (error) {
        console.error('Telemetry batch was not confirmed; it will be retried:', error);
      } finally {
        publishing = false;
      }
    }, 2000);
  } catch (error) {
    console.error('Failed to start simulator:', error);
  }
}

startSimulator();
