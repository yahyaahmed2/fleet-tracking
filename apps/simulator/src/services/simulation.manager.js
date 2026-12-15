import { QUEUE_NAME } from '../config/simulator.config.js';
import { createSimulatedDevice, createTelemetryBatch } from '../models/device.model.js';
import { fetchRoadRoute } from './route.service.js';
import { connectRabbitMQ, getChannel } from '../messaging/rabbitmq/publisher.js';

const simulatedDevices = new Map();
const confirmedTrackerDeviceIds = new Set();
let lastUpdate = Date.now();
let publishing = false;
let consumerChannel;

export async function startSimulationManager() {
  await connectRabbitMQ();
  const channel = getChannel();
  if (!channel) throw new Error('Simulator could not connect to RabbitMQ.');
  await attachCommandConsumer(channel);
  setInterval(async () => {
    const activeChannel = getChannel();
    if (activeChannel && activeChannel !== consumerChannel) {
      try { await attachCommandConsumer(activeChannel); }
      catch (error) { console.error('Failed to attach simulator command consumer:', error); }
    }
    if (publishing || !activeChannel || simulatedDevices.size === 0) return;
    publishing = true;
    try {
      const now = Date.now();
      const batch = createTelemetryBatch([...simulatedDevices.values()], now, (now - lastUpdate) / 1000);
      lastUpdate = now;
      for (const payload of batch) activeChannel.sendToQueue(QUEUE_NAME, payload, { persistent: true });
      await activeChannel.waitForConfirms();
    } catch (error) {
      console.error('Failed to publish dynamic device telemetry:', error);
    } finally { publishing = false; }
  }, 2000);
}

async function attachCommandConsumer(channel) {
  await channel.assertQueue('simulator_commands', { durable: true });
  await channel.consume('simulator_commands', (message) => {
    if (!message) return;
    void handleSimulationCommand(channel, message);
  });
  consumerChannel = channel;
}

export function registerInitialDevices(devices) {
  for (const device of devices) simulatedDevices.set(device.id, device);
}

export async function reconcileTrackerDevices(trackerDevices, routeConfigs, fetchRoute = fetchRoadRoute) {
  const trackerDevicesById = new Map(trackerDevices.map((device) => [device.id, device]));
  let removed = 0;
  let added = 0;

  for (const [deviceId, simulatedDevice] of simulatedDevices) {
    const trackerDevice = trackerDevicesById.get(deviceId);
    if (!trackerDevice) {
      if (confirmedTrackerDeviceIds.has(deviceId)) {
        simulatedDevices.delete(deviceId);
        removed += 1;
      }
      continue;
    }
    confirmedTrackerDeviceIds.add(deviceId);
    simulatedDevice.imei = trackerDevice.imei;
  }

  const routeConfigsById = new Map(routeConfigs.map((config) => [config.id, config]));
  const missingDevices = trackerDevices
    .filter((device) => !simulatedDevices.has(device.id))
    .map((device) => {
      const config = routeConfigsById.get(device.id);
      if (config) return { ...config, imei: device.imei };
      if (device.simulationRoute) {
        return {
          id: device.id,
          imei: device.imei,
          ...device.simulationRoute,
          speed: 40,
          battery: 100
        };
      }
      return null;
    })
    .filter(Boolean);
  const routeResults = await Promise.allSettled(missingDevices.map(async (config) => {
    const route = await fetchRoute(config.start, config.end);
    if (!Array.isArray(route) || route.length < 2) {
      throw new Error(`Tracker device ${config.id} has no usable simulation route.`);
    }
    return createSimulatedDevice(config, route, Date.now());
  }));

  for (let index = 0; index < routeResults.length; index += 1) {
    const result = routeResults[index];
    if (result.status === 'fulfilled') {
      simulatedDevices.set(result.value.id, result.value);
      confirmedTrackerDeviceIds.add(result.value.id);
      added += 1;
    } else {
      console.error(`Could not initialize Tracker device ${missingDevices[index].id}:`, result.reason);
    }
  }

  return { added, removed };
}

export async function handleSimulationCommand(channel, message) {
  try {
    const command = JSON.parse(message.content.toString());
    if (command.action === 'START_SIMULATION') {
      const route = await fetchRoadRoute(command.start, command.end);
      const device = createSimulatedDevice({ id: command.deviceId, imei: command.imei, speed: 40, battery: 100 }, route, Date.now());
      simulatedDevices.set(device.id, device);
      confirmedTrackerDeviceIds.add(device.id);
    } else if (command.action === 'STOP_SIMULATION') {
      simulatedDevices.delete(command.deviceId);
      confirmedTrackerDeviceIds.delete(command.deviceId);
    } else {
      throw new Error(`Unsupported simulator command: ${command.action}`);
    }
    await replyToCommand(channel, message, { success: true });
    channel.ack(message);
  } catch (error) {
    console.error('Failed to process simulator command:', error);
    try {
      await replyToCommand(channel, message, { success: false, error: error.message });
    } catch (replyError) {
      console.error('Failed to reply to simulator command:', replyError);
    }
    channel.ack(message);
  }
}

async function replyToCommand(channel, message, result) {
  const { replyTo, correlationId } = message.properties;
  if (replyTo && correlationId) {
    channel.sendToQueue(replyTo, Buffer.from(JSON.stringify(result)), { correlationId });
    await channel.waitForConfirms();
  }
}
