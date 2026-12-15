import assert from "node:assert/strict";
import test from "node:test";
import { DeviceModel } from "../models/device.model.js";
import { redisClient } from "../config/redis.js";
import {
    createDeviceHandler,
    getDevicesHandler,
    updateDeviceHandler
} from "../controllers/devices.controller.js";
import { getDevices, getSimulatorDevices } from "../services/device.service.js";
import { makeResponse } from "./test-utils.js";

test("creates a device with its verified owner and initial position", async () => {
    const originalCreate = DeviceModel.create;
    let created;
    DeviceModel.create = async (device) => {
        created = device;
        return { ...device, _id: device._id };
    };
    try {
        const response = makeResponse();
        await createDeviceHandler({
            body: { deviceId: "TRK-1", name: "Truck 1", imei: "123", lat: 30, lng: 31 },
            get: (name) => name === "x-user-id" ? "owner-1" : undefined
        }, response.response);
        assert.equal(response.statusCode, 201);
        assert.equal(created.ownerId, "owner-1");
        assert.deepEqual(created.lastPosition, {
            type: "Point",
            coordinates: [31, 30]
        });
    } finally {
        DeviceModel.create = originalCreate;
    }
});

test("includes saved simulation routes starting at the latest device position", async () => {
    const originalFind = DeviceModel.find;
    let projection;
    DeviceModel.find = (_filter, fields) => {
        projection = fields;
        return {
            sort() {
                return this;
            },
            lean: async () => [{
                _id: "TRK-1",
                imei: "123",
                lastPosition: { coordinates: [31.2, 30.1] },
                simulationEnd: { lat: 30.3, lng: 31.4 }
            }]
        };
    };
    try {
        assert.deepEqual(await getSimulatorDevices(), [{
            id: "TRK-1",
            imei: "123",
            simulationRoute: {
                start: { lat: 30.1, lng: 31.2 },
                end: { lat: 30.3, lng: 31.4 }
            }
        }]);
        assert.deepEqual(projection, {
            _id: 1,
            imei: 1,
            lastPosition: 1,
            simulationEnd: 1
        });
    } finally {
        DeviceModel.find = originalFind;
    }
});

test("updates only device name and IMEI fields", async () => {
    const originalFindOneAndUpdate = DeviceModel.findOneAndUpdate;
    let update;
    DeviceModel.findOneAndUpdate = (_filter, fields, options) => {
        update = { fields, options };
        return { lean: async () => ({ _id: "TRK-1", name: "Truck 1" }) };
    };
    try {
        const response = makeResponse();
        await updateDeviceHandler({
            params: { deviceId: "TRK-1" },
            body: { name: " Truck 1 " }
        }, response.response);
        assert.equal(response.statusCode, 200);
        assert.deepEqual(update, {
            fields: { $set: { name: "Truck 1" } },
            options: { new: true, runValidators: true }
        });
    } finally {
        DeviceModel.findOneAndUpdate = originalFindOneAndUpdate;
    }
});

test("lists only the device IDs supplied by the API gateway", async () => {
    const originalFind = DeviceModel.find;
    let query;
    let projection;
    DeviceModel.find = (filter, fields) => {
        query = filter;
        projection = fields;
        return {
            sort() {
                return this;
            },
            lean: async () => [{ _id: "TRK-1" }]
        };
    };
    try {
        const response = makeResponse();
        await getDevicesHandler({
            query: { deviceIds: ["TRK-1", "TRK-2", "TRK-1"] }
        }, response.response);
        assert.deepEqual(query, {
            _id: { $in: ["TRK-1", "TRK-2"] },
            deletedAt: { $exists: false }
        });
        assert.deepEqual(projection, { name: 1, lastPosition: 1, lastSeenAt: 1 });
        assert.deepEqual(response.body, { data: [{ _id: "TRK-1" }] });
    } finally {
        DeviceModel.find = originalFind;
    }
});

test("an empty gateway device scope returns no devices", async () => {
    const originalFind = DeviceModel.find;
    let query;
    DeviceModel.find = (filter) => {
        query = filter;
        return {
            sort() {
                return this;
            },
            lean: async () => []
        };
    };
    try {
        const response = makeResponse();
        await getDevicesHandler({ query: { deviceIds: "" } }, response.response);
        assert.deepEqual(query, {
            _id: { $in: [] },
            deletedAt: { $exists: false }
        });
        assert.deepEqual(response.body, { data: [] });
    } finally {
        DeviceModel.find = originalFind;
    }
});

test("caches device lists by access scope", async () => {
    const originalFind = DeviceModel.find;
    const redisProperties = {
        isReady: Object.getOwnPropertyDescriptor(redisClient, "isReady"),
        get: Object.getOwnPropertyDescriptor(redisClient, "get"),
        set: Object.getOwnPropertyDescriptor(redisClient, "set")
    };
    const cache = new Map();
    const queries = [];
    Object.defineProperty(redisClient, "isReady", { configurable: true, value: true });
    redisClient.get = async (key) => cache.get(key) ?? null;
    redisClient.set = async (key, value, options) => {
        assert.deepEqual(options, { EX: 2 });
        cache.set(key, value);
    };
    DeviceModel.find = (filter) => ({
        sort() {
            return this;
        },
        lean: async () => {
            queries.push(filter);
            return [{ _id: filter._id?.$in?.[0] ?? "TRK-ADMIN" }];
        }
    });

    try {
        const firstScope = { _id: { $in: ["TRK-1", "TRK-2"] } };
        const firstResult = await getDevices(firstScope);
        const sameScope = await getDevices({ _id: { $in: ["TRK-2", "TRK-1"] } });
        const differentScope = await getDevices({ _id: { $in: ["TRK-3"] } });
        const unrestrictedScope = await getDevices({});

        assert.deepEqual(firstResult, [{ _id: "TRK-1" }]);
        assert.deepEqual(sameScope, firstResult);
        assert.deepEqual(differentScope, [{ _id: "TRK-3" }]);
        assert.deepEqual(unrestrictedScope, [{ _id: "TRK-ADMIN" }]);
        assert.equal(queries.length, 3);
    } finally {
        DeviceModel.find = originalFind;
        for (const [property, descriptor] of Object.entries(redisProperties)) {
            if (descriptor) {
                Object.defineProperty(redisClient, property, descriptor);
            } else {
                delete redisClient[property];
            }
        }
    }
});
