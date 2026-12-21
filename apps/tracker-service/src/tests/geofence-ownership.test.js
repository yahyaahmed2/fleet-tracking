import assert from "node:assert/strict";
import test from "node:test";
import { GeofenceModel } from "../models/geofence.model.js";
import { evaluateGeofences } from "../services/geofence-monitor.service.js";

test("evaluates geofences assigned to the telemetry device", async () => {
    const originalFind = GeofenceModel.find;
    let geofenceQuery;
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
        assert.deepEqual(geofenceQuery, {
            active: true,
            deviceIds: "TRK-0001"
        });
    } finally {
        GeofenceModel.find = originalFind;
    }
});
