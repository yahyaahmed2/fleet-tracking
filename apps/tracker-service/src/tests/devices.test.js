import assert from "node:assert/strict";
import test from "node:test";
import { DeviceModel } from "../models/device.model.js";
import { UserModel } from "../models/user.model.js";
import { RoleModel } from "../models/role.model.js";
import { getDevices } from "../services/device.service.js";
import { redisClient } from "../config/redis.js";
import {
    requireOwnedDevice,
    setDeviceAccessFilter
} from "../middleware/authentication.js";
import { getDevicesHandler } from "../controllers/devices.controller.js";
import {
    assignDeviceToRole,
    assignUserToRole,
    getAllRoles
} from "../controllers/role.controller.js";
import {
    assignDeviceToUserHandler,
    unassignDeviceFromUserHandler,
    getUsersHandler,
    addUserHandler
} from "../controllers/admin.controller.js";
import { makeResponse } from "./test-utils.js";

test("loads devices shared through roles", async () => {
    const originalFind = DeviceModel.find;
    const originalRoleFind = RoleModel.find;
    let query;
    let projection;
    RoleModel.find = (filter, selectedFields) => {
        assert.deepEqual(filter, {
            users: "user-1",
            name: { $nin: ["admin", "user"] }
        });
        assert.deepEqual(selectedFields, { devices: 1 });
        return { lean: async () => [{ devices: ["TRK-SHARED"] }] };
    };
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
        const request = { user: { id: "user-1", role: "user" } };
        let continued = false;
        const response = makeResponse();
        await setDeviceAccessFilter(request, response.response, () => { continued = true; });
        assert.equal(continued, true);
        assert.deepEqual(await getDevices(request.deviceAccessFilter), [{ _id: "TRK-1" }]);
        assert.deepEqual(query, { _id: { $in: ["TRK-SHARED"] } });
        assert.deepEqual(projection, { name: 1, lastPosition: 1, lastSeenAt: 1 });
    } finally {
        DeviceModel.find = originalFind;
        RoleModel.find = originalRoleFind;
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
        const sharedScope = { _id: { $in: ["TRK-1", "TRK-2"] } };
        const firstResult = await getDevices(sharedScope);
        const sameScope = await getDevices({ _id: { $in: ["TRK-2", "TRK-1"] } });
        const differentScope = await getDevices({ _id: { $in: ["TRK-3"] } });
        const adminScope = await getDevices({});

        assert.deepEqual(firstResult, [{ _id: "TRK-1" }]);
        assert.deepEqual(sameScope, firstResult);
        assert.deepEqual(differentScope, [{ _id: "TRK-3" }]);
        assert.deepEqual(adminScope, [{ _id: "TRK-ADMIN" }]);
        assert.equal(queries.length, 3);
    }
    finally {
        DeviceModel.find = originalFind;
        for (const [property, descriptor] of Object.entries(redisProperties)) {
            if (descriptor) {
                Object.defineProperty(redisClient, property, descriptor);
            }
            else {
                delete redisClient[property];
            }
        }
    }
});

test("admin device access filter includes every device", async () => {
    const originalRoleFind = RoleModel.find;
    RoleModel.find = () => {
        throw new Error("Admins should not need role lookup.");
    };
    try {
        const request = { user: { id: "admin-1", role: "admin" } };
        let continued = false;
        const response = makeResponse();
        await setDeviceAccessFilter(request, response.response, () => { continued = true; });
        assert.equal(continued, true);
        assert.deepEqual(request.deviceAccessFilter, {});
    } finally {
        RoleModel.find = originalRoleFind;
    }
});

test("role assignment stores users and device IDs on the role", async () => {
    const originals = {
        roleFindById: RoleModel.findById,
        roleUpdateOne: RoleModel.updateOne,
        deviceFind: DeviceModel.find,
        userFind: UserModel.find
    };
    const roleId = "507f1f77bcf86cd799439012";
    const userId = "507f1f77bcf86cd799439011";
    const role = { _id: { toString: () => roleId }, name: "dispatcher" };
    const updates = [];

    RoleModel.findById = () => ({ lean: async () => role });
    RoleModel.updateOne = async (...args) => { updates.push(args); };
    DeviceModel.find = (filter) => ({
        lean: async () => filter._id.$in.map((_id) => ({ _id }))
    });
    UserModel.find = (filter) => ({
        lean: async () => filter._id.$in.map((_id) => ({ _id }))
    });

    try {
        const deviceResponse = makeResponse();
        await assignDeviceToRole({
            body: { roleId, devices: ["TRK-1"] }
        }, deviceResponse.response);
        assert.equal(deviceResponse.statusCode, 200);

        const userResponse = makeResponse();
        await assignUserToRole({
            body: { roleId, users: [userId] }
        }, userResponse.response);
        assert.equal(userResponse.statusCode, 200);

        assert.deepEqual(updates, [
            [
                { _id: role._id },
                { $addToSet: { devices: { $each: ["TRK-1"] } } }
            ],
            [
                { _id: role._id },
                { $addToSet: { users: { $each: [userId] } } }
            ]
        ]);
    } finally {
        RoleModel.findById = originals.roleFindById;
        RoleModel.updateOne = originals.roleUpdateOne;
        DeviceModel.find = originals.deviceFind;
        UserModel.find = originals.userFind;
    }
});

test("assigning a built-in role updates account authorization", async () => {
    const originals = {
        roleFindById: RoleModel.findById,
        userFind: UserModel.find,
        userUpdateMany: UserModel.updateMany,
        roleUpdateOne: RoleModel.updateOne
    };
    const roleId = "507f1f77bcf86cd799439012";
    const userIds = [
        "507f1f77bcf86cd799439011",
        "507f191e810c19729de860ea"
    ];
    const roleObjectId = { toString: () => roleId };
    const updates = [];
    let roleName = "admin";

    RoleModel.findById = () => ({
        lean: async () => ({
            _id: roleObjectId,
            name: roleName
        })
    });
    UserModel.find = (filter) => ({
        lean: async () => filter._id.$in.map((_id) => ({ _id }))
    });
    UserModel.updateMany = async (...args) => { updates.push(args); };
    RoleModel.updateOne = async () => {
        throw new Error("Built-in roles must update User.role.");
    };

    try {
        for (roleName of ["admin", "user"]) {
            const response = makeResponse();
            await assignUserToRole({
                body: { roleId, users: userIds }
            }, response.response);
            assert.equal(response.statusCode, 200);
        }

        assert.deepEqual(updates, ["admin", "user"].map(() => [
            { _id: { $in: userIds } },
            { $set: { role: roleObjectId } }
        ]));
    } finally {
        RoleModel.findById = originals.roleFindById;
        UserModel.find = originals.userFind;
        UserModel.updateMany = originals.userUpdateMany;
        RoleModel.updateOne = originals.roleUpdateOne;
    }
});

test("role list shows actual account assignments for built-in roles", async () => {
    const originals = {
        roleFind: RoleModel.find,
        userFind: UserModel.find
    };
    const adminRoleId = { toString: () => "admin-role-id" };
    const userRoleId = { toString: () => "user-role-id" };
    const roles = [
        { _id: adminRoleId, name: "admin", users: [], devices: [] },
        { _id: userRoleId, name: "user", users: [], devices: [] },
        {
            _id: { toString: () => "group-role-id" },
            name: "dispatch",
            users: ["group-user-id"],
            devices: ["TRK-1"]
        }
    ];
    RoleModel.find = () => ({
        sort() {
            return this;
        },
        lean: async () => roles
    });
    UserModel.find = (filter) => {
        assert.deepEqual(filter, {
            role: { $in: [adminRoleId, userRoleId] }
        });
        return {
            lean: async () => [
                { _id: "admin-user-id", role: adminRoleId },
                { _id: "regular-user-id", role: userRoleId }
            ]
        };
    };

    try {
        const response = makeResponse();
        await getAllRoles({}, response.response);
        assert.deepEqual(response.body.data.roles, [
            {
                _id: adminRoleId,
                name: "admin",
                users: ["admin-user-id"],
                devices: []
            },
            {
                _id: userRoleId,
                name: "user",
                users: ["regular-user-id"],
                devices: []
            },
            roles[2]
        ]);
    } finally {
        RoleModel.find = originals.roleFind;
        UserModel.find = originals.userFind;
    }
});

test("direct device assignment does not grant a user device access", async () => {
    const originalFind = DeviceModel.find;
    const originalRoleFind = RoleModel.find;
    const originalUpdateOne = DeviceModel.updateOne;
    const originalFindById = UserModel.findById;
    const selectedUserId = "507f1f77bcf86cd799439011";
    const otherUserId = "507f191e810c19729de860ea";
    const device = { _id: "TRK-1", name: "Test car", ownerId: undefined };

    UserModel.findById = (id) => ({
        lean: async () => id === selectedUserId ? { _id: selectedUserId } : null
    });
    RoleModel.find = () => ({ lean: async () => [] });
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
        lean: async () => filter._id.$in.includes(device._id)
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
        const selectedRequest = { user: { id: selectedUserId, role: "user" } };
        await setDeviceAccessFilter(selectedRequest, makeResponse().response, () => {});
        const selectedUserResponse = makeResponse();
        await getDevicesHandler(selectedRequest, selectedUserResponse.response);
        assert.deepEqual(selectedUserResponse.body.data, []);
        const otherRequest = { user: { id: otherUserId, role: "user" } };
        await setDeviceAccessFilter(otherRequest, makeResponse().response, () => {});
        const otherUserResponse = makeResponse();
        await getDevicesHandler(otherRequest, otherUserResponse.response);
        assert.deepEqual(otherUserResponse.body.data, []);

        const unassignResponse = makeResponse();
        await unassignDeviceFromUserHandler({
            params: { userId: selectedUserId, deviceId: device._id }
        }, unassignResponse.response);
        const afterUnassignResponse = makeResponse();
        const afterUnassignRequest = {
            user: { id: selectedUserId, role: "user" }
        };
        await setDeviceAccessFilter(afterUnassignRequest, makeResponse().response, () => {});
        await getDevicesHandler(
            afterUnassignRequest,
            afterUnassignResponse.response
        );
        assert.deepEqual(afterUnassignResponse.body.data, []);
    } finally {
        DeviceModel.find = originalFind;
        RoleModel.find = originalRoleFind;
        DeviceModel.updateOne = originalUpdateOne;
        UserModel.findById = originalFindById;
    }
});

test("admin user list returns all account roles without credentials", async () => {
    const originalFind = UserModel.find;
    const originalFindRole = RoleModel.findOne;
    const roleId = { toString: () => "507f1f77bcf86cd799439012" };
    const users = [
        {
            _id: "507f1f77bcf86cd799439011",
            email: "driver@example.test",
            role: { name: "user" },
            createdAt: new Date("2026-01-01T00:00:00.000Z")
        },
        {
            _id: "507f191e810c19729de860ea",
            email: "admin@example.test",
            role: { name: "admin" },
            createdAt: new Date("2026-01-02T00:00:00.000Z")
        }
    ];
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
        assert.deepEqual(query, {});
        assert.deepEqual(projection, {
            _id: 1,
            email: 1,
            role: 1,
            createdAt: 1
        });
        assert.deepEqual(response.body, {
            data: [
                {
                    _id: "507f1f77bcf86cd799439011",
                    email: "driver@example.test",
                    role: "user",
                    createdAt: users[0].createdAt
                },
                {
                    _id: "507f191e810c19729de860ea",
                    email: "admin@example.test",
                    role: "admin",
                    createdAt: users[1].createdAt
                }
            ]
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

test("history access rejects directly assigned devices", async () => {
    const originalFindOne = DeviceModel.findOne;
    const originalRoleFind = RoleModel.find;
    let query;
    RoleModel.find = () => ({ lean: async () => [] });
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
            { params: { id: "TRK-1" }, user: { id: "user-2", role: "user" } },
            response,
            () => { continued = true; }
        );
        assert.deepEqual(query, {
            $and: [
                { _id: "TRK-1" },
                { _id: { $in: [] } }
            ]
        });
        assert.equal(statusCode, 404);
        assert.equal(continued, false);
    } finally {
        DeviceModel.findOne = originalFindOne;
        RoleModel.find = originalRoleFind;
    }
});

test("history access allows a device shared through the user's role", async () => {
    const originalFindOne = DeviceModel.findOne;
    const originalRoleFind = RoleModel.find;
    const role = { devices: ["TRK-1"] };
    let query;
    let continued = false;
    RoleModel.find = () => ({ lean: async () => [role] });
    DeviceModel.findOne = (filter) => {
        query = filter;
        return { lean: async () => ({ _id: "TRK-1" }) };
    };
    const response = makeResponse();
    try {
        await requireOwnedDevice(
            { params: { id: "TRK-1" }, user: { id: "user-2", role: "user" } },
            response.response,
            () => { continued = true; }
        );
        assert.equal(continued, true);
        assert.deepEqual(query, {
            $and: [
                { _id: "TRK-1" },
                { _id: { $in: ["TRK-1"] } }
            ]
        });
    } finally {
        DeviceModel.findOne = originalFindOne;
        RoleModel.find = originalRoleFind;
    }
});
