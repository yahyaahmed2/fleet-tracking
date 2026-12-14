import assert from "node:assert/strict";
import test from "node:test";
import { DeviceModel } from "../models/device.model.js";
import { RoleModel } from "../models/role.model.js";
import { getDeviceAccess } from "../services/user-access.service.js";

test("returns a unique device scope from a custom role", async () => {
    const originalFind = RoleModel.find;
    const originalDeviceFind = DeviceModel.find;
    let query;
    let deviceQuery;
    RoleModel.find = (filter, projection) => {
        query = { filter, projection };
        return {
            lean: async () => [
                { devices: ["TRK-1", "TRK-2"] },
                { devices: ["TRK-2"] }
            ]
        };
    };
    DeviceModel.find = (filter, projection) => {
        deviceQuery = { filter, projection };
        return { lean: async () => [{ _id: "TRK-3" }, { _id: "TRK-2" }] };
    };
    try {
        assert.deepEqual(await getDeviceAccess({ id: "user-1", role: "fleet-ops" }), [
            "TRK-1",
            "TRK-2",
            "TRK-3"
        ]);
        assert.deepEqual(query, {
            filter: {
                users: "user-1",
                name: { $nin: ["admin", "user"] }
            },
            projection: { devices: 1 }
        });
        assert.deepEqual(deviceQuery, {
            filter: { ownerId: "user-1", deletedAt: { $exists: false } },
            projection: { _id: 1 }
        });
    } finally {
        RoleModel.find = originalFind;
        DeviceModel.find = originalDeviceFind;
    }
});

test("grants fixed-role users access to all devices", async () => {
    const originalFind = RoleModel.find;
    const originalDeviceFind = DeviceModel.find;
    RoleModel.find = () => {
        throw new Error("Fixed-role users have access to every device.");
    };
    DeviceModel.find = () => {
        throw new Error("Fixed-role users have access to every device.");
    };
    try {
        assert.equal(await getDeviceAccess({ id: "user-1", role: "user" }), undefined);
    } finally {
        RoleModel.find = originalFind;
        DeviceModel.find = originalDeviceFind;
    }
});

test("does not query role data for administrators", async () => {
    const originalFind = RoleModel.find;
    const originalDeviceFind = DeviceModel.find;
    RoleModel.find = () => {
        throw new Error("Admins have access to every device.");
    };
    DeviceModel.find = () => {
        throw new Error("Admins have access to every device.");
    };
    try {
        assert.equal(await getDeviceAccess({ id: "admin-1", role: "admin" }), undefined);
    } finally {
        RoleModel.find = originalFind;
        DeviceModel.find = originalDeviceFind;
    }
});
