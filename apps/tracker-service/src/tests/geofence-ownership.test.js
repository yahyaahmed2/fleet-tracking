import assert from "node:assert/strict";
import test from "node:test";
import { DeviceModel } from "../models/device.model.js";
import { GeofenceModel } from "../models/geofence.model.js";
import { evaluateGeofences } from "../services/geofence-monitor.service.js";

test("evaluates only geofences owned by the telemetry device owner", async () => {
    const originalFindById = DeviceModel.findById;
    const originalFind = GeofenceModel.find;
    let deviceQuery;
    let geofenceQuery;
    DeviceModel.findById = (deviceId, projection) => {
        deviceQuery = { deviceId, projection };
        return { lean: async () => ({ ownerId: "user-1" }) };
    };
    GeofenceModel.find = (query) => {
        geofenceQuery = query;
        return { lean: async () => [] };
    };
    try {
        assert.deepEqual(await evaluateGeofences({
            deviceId: "TRK-0001",
            recordedAt: "2026-11-08T00:00:00Z",
            lat: 30,
            lng: 31
        }), []);
        assert.deepEqual(deviceQuery, {
            deviceId: "TRK-0001",
            projection: { ownerId: 1 }
        });
        assert.deepEqual(geofenceQuery, {
            ownerId: "user-1",
            active: true,
            deviceIds: "TRK-0001"
        });
    } finally {
        DeviceModel.findById = originalFindById;
        GeofenceModel.find = originalFind;
    }
});
