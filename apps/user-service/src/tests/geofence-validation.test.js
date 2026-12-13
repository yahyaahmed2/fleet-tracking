import assert from "node:assert/strict";
import test from "node:test";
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
