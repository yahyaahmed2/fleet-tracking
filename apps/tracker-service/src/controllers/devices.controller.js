import { getDevices, getSimulatorDevices } from "../services/device.service.js";
import { sendSimulatorCommand } from "../services/simulator-command.service.js";
import { DeviceModel } from "../models/device.model.js";

export async function getDevicesHandler(request, response) {
    try {
        const requestedDeviceIds = request.query.deviceIds;
        const deviceIds = requestedDeviceIds === undefined
            ? undefined
            : [...new Set(
                (Array.isArray(requestedDeviceIds) ? requestedDeviceIds : [requestedDeviceIds])
                    .filter((deviceId) => typeof deviceId === "string" && deviceId !== "")
            )];
        const accessFilter = deviceIds === undefined
            ? {}
            : { _id: { $in: deviceIds } };
        const devices = await getDevices(accessFilter);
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
    const existing = await DeviceModel.findOne({
      _id: id,
      deletedAt: { $exists: false }
    }).lean();
    const userId = req.get("x-user-id");
    if (existing && existing.ownerId?.toString() !== userId) {
      return res.status(409).json({ success: false, error: 'Device ID is already registered.' });
    }
    const fields = {
      name: name.trim(),
      imei: imei.trim(),
      lastSeenAt: new Date(),
      lastPosition: { type: 'Point', coordinates: [startLng, startLat] },
      simulationEnd: { lat: endLat, lng: endLng },
      speed: 0,
      heading: 0,
      ignition: true
    };
    let device;
    try {
      device = existing
        ? await DeviceModel.findOneAndUpdate(
          { _id: id, ownerId: userId, deletedAt: { $exists: false } },
          { $set: fields },
          { new: true, runValidators: true }
        )
        : await DeviceModel.create({ _id: id, ownerId: userId, imei: imei.trim(), ...fields });
    } catch (error) {
      if (error?.code === 11000) {
        return res.status(409).json({ success: false, error: 'Device ID is already registered.' });
      }
      throw error;
    }
    if (!device) {
      return res.status(409).json({ success: false, error: 'Device ID is already registered.' });
    }
    await sendSimulatorCommand({
      action: 'START_SIMULATION', deviceId: id, name: name.trim(), imei: imei.trim(),
      start: { lat: startLat, lng: startLng }, end: { lat: endLat, lng: endLng },
    });
    res.status(201).json({ success: true, data: { id, name: name.trim(), imei: imei.trim(), lastPosition: device.lastPosition, lastSeenAt: device.lastSeenAt } });
  } catch (error) {
    console.error('Failed to start device simulation:', error);
    res.status(500).json({ success: false, error: error.message });
  }
}

export async function createDeviceHandler(request, response) {
    const { deviceId, name, imei, lat, lng } = request.body ?? {};
    if (typeof deviceId !== "string" || !deviceId.trim() ||
        typeof name !== "string" || !name.trim() ||
        typeof imei !== "string" || !imei.trim() ||
        !Number.isFinite(lat) || lat < -90 || lat > 90 ||
        !Number.isFinite(lng) || lng < -180 || lng > 180) {
        response.status(400).json({
            error: "Provide a device ID, name, IMEI, and valid latitude and longitude."
        });
        return;
    }
    try {
        const device = await DeviceModel.create({
            _id: deviceId.trim(),
            ownerId: request.get("x-user-id"),
            name: name.trim(),
            imei: imei.trim(),
            lastSeenAt: new Date(),
            lastPosition: { type: "Point", coordinates: [lng, lat] },
            speed: 0,
            heading: 0,
            ignition: false
        });
        response.status(201).json({ data: device });
    } catch (error) {
        if (error?.code === 11000) {
            response.status(409).json({ error: "Device ID is already registered." });
            return;
        }
        console.error("Failed to create device:", error);
        response.status(500).json({ error: "Failed to create device." });
    }
}

export async function getDeviceHandler(request, response) {
    try {
        const device = await DeviceModel.findOne({
            _id: request.params.deviceId,
            deletedAt: { $exists: false }
        }).lean();
        if (!device) {
            response.status(404).json({ error: "Device not found." });
            return;
        }
        response.json({ data: device });
    } catch (error) {
        console.error("Failed to fetch device:", error);
        response.status(500).json({ error: "Failed to fetch device." });
    }
}

export async function updateDeviceHandler(request, response) {
    const input = request.body ?? {};
    const fields = Object.keys(input);
    if (fields.length === 0 ||
        fields.some((field) => !["name", "imei"].includes(field)) ||
        fields.some((field) => typeof input[field] !== "string" || !input[field].trim())) {
        response.status(400).json({ error: "Only non-empty name and IMEI fields may be updated." });
        return;
    }
    try {
        const device = await DeviceModel.findOneAndUpdate(
            { _id: request.params.deviceId, deletedAt: { $exists: false } },
            { $set: Object.fromEntries(fields.map((field) => [field, input[field].trim()])) },
            { new: true, runValidators: true }
        ).lean();
        if (!device) {
            response.status(404).json({ error: "Device not found." });
            return;
        }
        response.json({ data: device });
    } catch (error) {
        console.error("Failed to update device:", error);
        response.status(500).json({ error: "Failed to update device." });
    }
}

export async function deleteDeviceHandler(request, response) {
    try {
        const device = await DeviceModel.findOne({
            _id: request.params.deviceId,
            deletedAt: { $exists: false }
        }).lean();
        if (!device) {
            response.status(404).json({ error: "Device not found." });
            return;
        }
        await sendSimulatorCommand({
            action: "STOP_SIMULATION",
            deviceId: request.params.deviceId
        }, true);
        await DeviceModel.updateOne(
            { _id: request.params.deviceId, deletedAt: { $exists: false } },
            { $set: { deletedAt: new Date() } }
        );
        response.status(204).end();
    } catch (error) {
        console.error("Failed to delete device:", error);
        response.status(503).json({ error: "Unable to stop the simulator and delete the device." });
    }
}
