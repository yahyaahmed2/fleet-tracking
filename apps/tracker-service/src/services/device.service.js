import { createHash } from "node:crypto";
import { DeviceModel } from "../models/device.model.js";
import RoleModel from "../models/role.model.js";
import { redisClient } from "../config/redis.js";

const DEVICE_LIST_CACHE_TTL_SECONDS = 2;

export function buildDeviceListCacheKey(accessFilter) {
    const filter = accessFilter?._id?.$in
        ? { _id: { $in: accessFilter._id.$in.map(String).sort() } }
        : accessFilter;
    const digest = createHash("sha256").update(JSON.stringify(filter)).digest("hex");
    return `devices:list:v1:${digest}`;
}

export async function getDeviceAccessFilter(user) {
    if (user.role === "admin") {
        return {};
    }

    const roles = await RoleModel.find(
        {
            users: user.id,
            name: { $nin: ["admin", "user"] }
        },
        { devices: 1 }
    ).lean();
    const roleDevices = roles.flatMap((role) => role.devices ?? []);

    return { _id: { $in: roleDevices } };
}

export async function getDevices(accessFilter) {
    const cacheKey = buildDeviceListCacheKey(accessFilter);
    if (redisClient.isReady) {
        try {
            const cachedDevices = await redisClient.get(cacheKey);
            if (cachedDevices !== null) {
                return JSON.parse(cachedDevices);
            }
        }
        catch (error) {
            console.error("Failed to read device list from Redis cache:", error);
        }
    }

    const devices = await DeviceModel.find(accessFilter, {
        name: 1,
        lastPosition: 1,
        lastSeenAt: 1
    })
        .sort({ _id: 1 })
        .lean();

    if (redisClient.isReady) {
        try {
            await redisClient.set(cacheKey, JSON.stringify(devices), {
                EX: DEVICE_LIST_CACHE_TTL_SECONDS
            });
        }
        catch (error) {
            console.error("Failed to write device list to Redis cache:", error);
        }
    }

    return devices;
}

export async function getSimulatorDevices() {
    const devices = await DeviceModel.find({}, { _id: 1, imei: 1 })
        .sort({ _id: 1 })
        .lean();

    return devices.map((device) => ({
        id: device._id,
        imei: device.imei
    }));
}
