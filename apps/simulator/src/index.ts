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
  start: Waypoint;
  end: Waypoint;
  route: Waypoint[];
  currentIndex: number;
  direction: number; // 1 for forward, -1 for return trip
  speed: number;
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
        return {
          id: config.id,
          imei: config.imei,
          start: config.start,
          end: config.end,
          route: forwardRoute,
          currentIndex: 0,
          direction: 1, // 1 = A to B, -1 = B to A
          speed: config.speed,
          battery: config.battery,
        };
      })
    );

    console.log('Real road routes loaded! Publishing telemetry every 2s...');
    await connectRabbitMQ();

    let publishing = false;
    setInterval(async () => {
      // Keep a single batch in flight so slow confirms cannot pile up unbounded
      // telemetry batches in memory.
      if (publishing) return;
      const activeChannel = channel;
      if (!activeChannel) return;
      publishing = true;

      try {
      devices.forEach((device) => {
        const route = device.route;
        
        // Advance along the road coordinates array
        device.currentIndex += device.direction;

        // When reaching the end of the road route, reverse direction (Trip A -> B, then B -> A)
        if (device.currentIndex >= route.length) {
          device.direction = -1;
          device.currentIndex = route.length - 2;
        } else if (device.currentIndex < 0) {
          device.direction = 1;
          device.currentIndex = 1;
        }

        const prevPoint = route[device.currentIndex - device.direction];
        const currentPoint = route[device.currentIndex];

        const heading = calculateHeading(prevPoint.lat, prevPoint.lng, currentPoint.lat, currentPoint.lng);

        const payload = {
          messageId: randomUUID(),
          deviceId: device.id,
          imei: device.imei,
          recordedAt: new Date().toISOString(),
          lat: Number(currentPoint.lat.toFixed(5)),
          lng: Number(currentPoint.lng.toFixed(5)),
          speed: device.speed + Math.floor(Math.random() * 5),
          heading: heading,
          ignition: true,
          battery: device.battery,
        };

        activeChannel.sendToQueue(
          QUEUE_NAME,
          Buffer.from(JSON.stringify(payload)),
          { persistent: true },
        );
      });
      // A confirm channel acknowledges the batch only once RabbitMQ has
      // accepted every publish. Failed batches are logged; the next tick
      // continues with newly generated telemetry after reconnecting.
      await activeChannel.waitForConfirms();
      } catch (error) {
        console.error('Telemetry batch was not confirmed:', error);
      } finally {
        publishing = false;
      }
    }, 2000);
  } catch (error) {
    console.error('Failed to start simulator:', error);
  }
}

startSimulator();
