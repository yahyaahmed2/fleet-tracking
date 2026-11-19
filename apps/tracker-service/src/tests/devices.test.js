import assert from "node:assert/strict";
import test from "node:test";
import { DeviceModel } from "../models/device.model.js";
import { getDevices } from "../services/device.service.js";
import { requireOwnedDevice } from "../middleware/authentication.js";

test("loads only devices owned by the requested user", async () => {
    const originalFind = DeviceModel.find;
    let query;
    let projection;
    DeviceModel.find = (filter, selectedFields) => {
        query = filter;
        projection = selectedFields;
        return {
            sort(sortOrder) {
                assert.deepEqual(sortOrder, { _id: 1 });
                return this;
            },
            lean: async () => [{ _id: "TRK-1" }]
        };
    };
    try {
        assert.deepEqual(await getDevices("user-1"), [{ _id: "TRK-1" }]);
        assert.deepEqual(query, { ownerId: "user-1" });
        assert.deepEqual(projection, { name: 1, lastPosition: 1, lastSeenAt: 1 });
    } finally {
        DeviceModel.find = originalFind;
    }
});

test("history access checks both device ID and authenticated owner", async () => {
    const originalFindOne = DeviceModel.findOne;
    let query;
    DeviceModel.findOne = (filter) => {
        query = filter;
        return { lean: async () => null };
    };
    let statusCode = 200;
    let continued = false;
    const response = {
        status(code) {
            statusCode = code;
            return this;
        },
        json() {
            return this;
        }
    };
    try {
        await requireOwnedDevice(
            { params: { id: "TRK-1" }, user: { id: "user-2" } },
            response,
            () => { continued = true; }
        );
        assert.deepEqual(query, { _id: "TRK-1", ownerId: "user-2" });
        assert.equal(statusCode, 404);
        assert.equal(continued, false);
    } finally {
        DeviceModel.findOne = originalFindOne;
    }
});
