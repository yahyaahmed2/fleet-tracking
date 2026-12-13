import { getDevices, getSimulatorDevices } from "../services/device.service.js";
import { DeviceModel } from "../models/device.model.js";
import amqp from "amqplib";
import { RABBITMQ_URL, SIMULATOR_COMMAND_QUEUE } from "../config/rabbitmq.js";

let commandChannelPromise;
async function getCommandChannel() {
    if (!commandChannelPromise) {
        commandChannelPromise = amqp.connect(RABBITMQ_URL).then(async (connection) => {
            const channel = await connection.createConfirmChannel();
            await channel.assertQueue(SIMULATOR_COMMAND_QUEUE, { durable: true });
            return channel;
        }).catch((error) => { commandChannelPromise = undefined; throw error; });
    }
    return commandChannelPromise;
}

export async function getDevicesHandler(request, response) {
    try {
        const devices = await getDevices(request.deviceAccessFilter);
        response.json({ data: devices });
    }
    catch (error) {
        console.error("Failed to fetch devices:", error);
        response.status(500).json({ error: "Failed to fetch devices." });
    }
}

export async function getSimulatorDevicesHandler(_request, response) {
    try {
        const devices = await getSimulatorDevices();
        response.json({ data: devices });
    }
    catch (error) {
        console.error("Failed to fetch simulator devices:", error);
        response.status(500).json({ error: "Failed to fetch simulator devices." });
    }
}

export async function createAndSimulateDevice(req, res) {
  try {
    const { deviceId, name, imei, startLat, startLng, endLat, endLng } = req.body;
    const validCoordinate = (value, min, max) => typeof value === 'number' && Number.isFinite(value) && value >= min && value <= max;
    if (typeof deviceId !== 'string' || !deviceId.trim() || typeof name !== 'string' || !name.trim() || typeof imei !== 'string' || !imei.trim() ||
        !validCoordinate(startLat, -90, 90) || !validCoordinate(endLat, -90, 90) ||
        !validCoordinate(startLng, -180, 180) || !validCoordinate(endLng, -180, 180)) {
      return res.status(400).json({ success: false, error: 'Provide a device ID, name, IMEI, and valid start/end coordinates.' });
    }
    const id = deviceId.trim();
    const existing = await DeviceModel.findById(id).lean();
    if (existing && existing.ownerId?.toString() !== req.user.id) {
      return res.status(409).json({ success: false, error: 'Device ID is already registered.' });
    }
    const fields = {
      name: name.trim(),
      imei: imei.trim(),
      lastSeenAt: new Date(),
      lastPosition: { type: 'Point', coordinates: [startLng, startLat] },
      speed: 0,
      heading: 0,
      ignition: true
    };
    let device;
    try {
      device = existing
        ? await DeviceModel.findOneAndUpdate(
          { _id: id, ownerId: req.user.id },
          { $set: fields },
          { new: true, runValidators: true }
        )
        : await DeviceModel.create({ _id: id, ownerId: req.user.id, imei: imei.trim(), ...fields });
    } catch (error) {
      if (error?.code === 11000) {
        return res.status(409).json({ success: false, error: 'Device ID is already registered.' });
      }
      throw error;
    }
    if (!device) {
      return res.status(409).json({ success: false, error: 'Device ID is already registered.' });
    }
    const channel = await getCommandChannel();
    channel.sendToQueue(SIMULATOR_COMMAND_QUEUE, Buffer.from(JSON.stringify({
      action: 'START_SIMULATION', deviceId: id, name: name.trim(), imei: imei.trim(),
      start: { lat: startLat, lng: startLng }, end: { lat: endLat, lng: endLng },
    })), { persistent: true });
    await channel.waitForConfirms();
    res.status(201).json({ success: true, data: { id, name: name.trim(), imei: imei.trim(), lastPosition: device.lastPosition, lastSeenAt: device.lastSeenAt } });
  } catch (error) {
    console.error('Failed to start device simulation:', error);
    res.status(500).json({ success: false, error: error.message });
  }
}
