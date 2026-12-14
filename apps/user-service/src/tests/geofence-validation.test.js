import assert from "node:assert/strict";
import { once } from "node:events";
import { createServer } from "node:http";
import express from "express";
import test from "node:test";
import { geofenceRouter } from "../routes/geofence.routes.js";
import {
    validateGeofenceInput,
    validateGeofencePatchInput
} from "../services/geofence.validation.js";

test("validates complete geofence shapes and partial updates", () => {
    assert.equal(validateGeofenceInput({
        name: "Depot",
        type: "circle",
        center: { lat: 30, lng: 31 },
        radiusMeters: 500
    }), undefined);
    assert.equal(validateGeofenceInput({
        name: "Fence",
        type: "polygon",
        coordinates: [[31, 30], [32, 30], [32, 31]]
    }), undefined);
    assert.equal(validateGeofenceInput({
        name: "Bad",
        type: "circle",
        center: { lat: 91, lng: 31 },
        radiusMeters: 0
    })?.length > 0, true);
    assert.equal(validateGeofencePatchInput({ active: false }), undefined);
    assert.equal(validateGeofencePatchInput({ active: "false" })?.length > 0, true);
});

test("allows only admins to mutate geofences", async (t) => {
    const app = express();
    app.use(express.json());
    app.use((request, _response, next) => {
        request.user = { id: "user-1", role: "user" };
        next();
    });
    app.use(geofenceRouter);

    const server = createServer(app);
    server.listen(0, "127.0.0.1");
    await once(server, "listening");
    t.after(() => new Promise((resolve) => server.close(resolve)));

    const baseUrl = `http://127.0.0.1:${server.address().port}`;
    for (const [method, path] of [
        ["POST", "/geofences"],
        ["PATCH", "/geofences/507f1f77bcf86cd799439011"],
        ["DELETE", "/geofences/507f1f77bcf86cd799439011"],
        ["PUT", "/geofences/507f1f77bcf86cd799439011/devices"]
    ]) {
        const response = await fetch(`${baseUrl}${path}`, {
            method,
            headers: { "content-type": "application/json" },
            body: JSON.stringify({})
        });
        assert.equal(response.status, 403, `${method} ${path}`);
    }
});
