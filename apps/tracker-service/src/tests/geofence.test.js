import assert from "node:assert/strict";
import test from "node:test";
import {
    isPointInCircle,
    isPointInPolygon
} from "../services/geofence.geometry.js";
import {
    validateGeofenceInput,
    validateGeofencePatchInput
} from "../services/geofence.validation.js";

test("checks circle boundary and points on either side", () => {
    const center = { lat: 0, lng: 0 };
    assert.equal(isPointInCircle(center, center, 100), true);
    assert.equal(isPointInCircle({ lat: 0, lng: 0.0005 }, center, 100), true);
    assert.equal(isPointInCircle({ lat: 0, lng: 0.002 }, center, 100), false);
});

test("checks polygon interior, exterior, and boundary", () => {
    const square = [[0, 0], [2, 0], [2, 2], [0, 2]];
    assert.equal(isPointInPolygon({ lat: 1, lng: 1 }, square), true);
    assert.equal(isPointInPolygon({ lat: 3, lng: 1 }, square), false);
    assert.equal(isPointInPolygon({ lat: 0, lng: 1 }, square), true);
});

test("validates complete shapes and partial updates independently", () => {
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
