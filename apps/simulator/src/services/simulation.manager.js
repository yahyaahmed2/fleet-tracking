import { QUEUE_NAME } from '../config/simulator.config.js';
import { createSimulatedDevice, createTelemetryBatch } from '../models/device.model.js';
import { fetchRoadRoute } from './route.service.js';
import { connectRabbitMQ, getChannel } from '../messaging/rabbitmq/publisher.js';

const simulatedDevices = new Map();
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
    void handleCommand(channel, message);
  });
  consumerChannel = channel;
}

export function registerInitialDevices(devices) {
  for (const device of devices) simulatedDevices.set(device.id, device);
}

async function handleCommand(channel, message) {
  try {
    const command = JSON.parse(message.content.toString());
    if (command.action !== 'START_SIMULATION') { channel.ack(message); return; }
    const route = await fetchRoadRoute(command.start, command.end);
    const device = createSimulatedDevice({ id: command.deviceId, imei: command.imei, speed: 40, battery: 100 }, route, Date.now());
    simulatedDevices.set(device.id, device);
    channel.ack(message);
  } catch (error) {
    console.error('Failed to process simulator command:', error);
    channel.nack(message, false, false);
  }
}
