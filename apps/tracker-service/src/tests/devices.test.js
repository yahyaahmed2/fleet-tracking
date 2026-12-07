import assert from "node:assert/strict";
import test from "node:test";
import { DeviceModel } from "../models/device.model.js";
import { UserModel } from "../models/user.model.js";
import { RoleModel } from "../models/role.model.js";
import { getDevices } from "../services/device.service.js";
import { requireOwnedDevice } from "../middleware/authentication.js";
import { getDevicesHandler } from "../controllers/devices.controller.js";
import {
    assignDeviceToUserHandler,
    unassignDeviceFromUserHandler,
    getUsersHandler,
    addUserHandler
} from "../controllers/admin.controller.js";
import { makeResponse } from "./test-utils.js";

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

test("admin assignment changes which user sees a device", async () => {
    const originalFind = DeviceModel.find;
    const originalUpdateOne = DeviceModel.updateOne;
    const originalFindById = UserModel.findById;
    const selectedUserId = "507f1f77bcf86cd799439011";
    const otherUserId = "507f191e810c19729de860ea";
    const device = { _id: "TRK-1", name: "Test car", ownerId: undefined };

    UserModel.findById = (id) => ({
        lean: async () => id === selectedUserId ? { _id: selectedUserId } : null
    });
    DeviceModel.updateOne = async (filter, update) => {
        if (filter._id !== device._id ||
            (filter.ownerId !== undefined && filter.ownerId !== device.ownerId)) {
            return { matchedCount: 0 };
        }
        if (update.$set) {
            device.ownerId = update.$set.ownerId;
        }
        if (update.$unset) {
            device.ownerId = undefined;
        }
        return { matchedCount: 1 };
    };
    DeviceModel.find = (filter) => ({
        sort() {
            return this;
        },
        lean: async () => filter.ownerId === device.ownerId && device.ownerId
            ? [{ _id: device._id, name: device.name }]
            : []
    });

    try {
        const assignResponse = makeResponse();
        await assignDeviceToUserHandler({
            params: { userId: selectedUserId, deviceId: device._id }
        }, assignResponse.response);
        assert.deepEqual(assignResponse.body, {
            data: { userId: selectedUserId, deviceId: device._id }
        });
        const selectedUserResponse = makeResponse();
        await getDevicesHandler({ user: { id: selectedUserId } }, selectedUserResponse.response);
        assert.deepEqual(selectedUserResponse.body.data, [
            { _id: device._id, name: device.name }
        ]);
        const otherUserResponse = makeResponse();
        await getDevicesHandler({ user: { id: otherUserId } }, otherUserResponse.response);
        assert.deepEqual(otherUserResponse.body.data, []);

        const unassignResponse = makeResponse();
        await unassignDeviceFromUserHandler({
            params: { userId: selectedUserId, deviceId: device._id }
        }, unassignResponse.response);
        const afterUnassignResponse = makeResponse();
        await getDevicesHandler(
            { user: { id: selectedUserId } },
            afterUnassignResponse.response
        );
        assert.deepEqual(afterUnassignResponse.body.data, []);
    } finally {
        DeviceModel.find = originalFind;
        DeviceModel.updateOne = originalUpdateOne;
        UserModel.findById = originalFindById;
    }
});

test("admin user list returns regular users without credential fields", async () => {
    const originalFind = UserModel.find;
    const originalFindRole = RoleModel.findOne;
    const roleId = { toString: () => "507f1f77bcf86cd799439012" };
    const users = [{
        _id: "507f1f77bcf86cd799439011",
        email: "driver@example.test",
        role: { name: "user" },
        createdAt: new Date("2026-01-01T00:00:00.000Z")
    }];
    let query;
    let projection;
    RoleModel.findOne = () => ({
        lean: async () => ({ _id: roleId, name: "user" })
    });
    UserModel.find = (filter, selectedFields) => {
        query = filter;
        projection = selectedFields;
        return {
            populate() {
                return this;
            },
            lean: async () => users
        };
    };
    try {
        const response = makeResponse();
        await getUsersHandler({}, response.response);
        assert.deepEqual(query, { role: roleId });
        assert.deepEqual(projection, {
            _id: 1,
            email: 1,
            role: 1,
            createdAt: 1
        });
        assert.deepEqual(response.body, {
            data: [{
                _id: "507f1f77bcf86cd799439011",
                email: "driver@example.test",
                role: "user",
                createdAt: users[0].createdAt
            }]
        });
    } finally {
        UserModel.find = originalFind;
        RoleModel.findOne = originalFindRole;
    }
});

test("admin add user creates a regular user without returning credentials", async () => {
    const originalCreate = UserModel.create;
    const originalFindRole = RoleModel.findOne;
    const roleId = { toString: () => "507f1f77bcf86cd799439012" };
    let created;
    const createdAt = new Date("2026-01-01T00:00:00.000Z");
    RoleModel.findOne = () => ({
        lean: async () => ({ _id: roleId, name: "user" })
    });
    UserModel.create = async (input) => {
        created = input;
        return {
            _id: { toString: () => "507f1f77bcf86cd799439011" },
            email: input.email,
            role: input.role,
            createdAt
        };
    };
    try {
        const response = makeResponse();
        await addUserHandler({
            body: {
                email: "  Driver@Example.Test  ",
                password: "private-password"
            }
        }, response.response);

        assert.equal(created.email, "driver@example.test");
        assert.equal(created.role.toString(), "507f1f77bcf86cd799439012");
        assert.match(created.passwordHash, /^scrypt\$/);
        assert.equal(response.statusCode, 201);
        assert.deepEqual(response.body, {
            data: {
                _id: "507f1f77bcf86cd799439011",
                email: "driver@example.test",
                role: "user",
                createdAt
            }
        });
    } finally {
        UserModel.create = originalCreate;
        RoleModel.findOne = originalFindRole;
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
