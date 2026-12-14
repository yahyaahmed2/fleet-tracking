import { TelemetryModel } from "../models/telemetry.model.js";
import { DeviceModel } from "../models/device.model.js";
import { HISTORY_RETENTION_MS } from "../utils/historyParams.constants.js";

export function buildTelemetryHistoryFilter(deviceId, from, to) {
    return {
        deviceId,
        recordedAt: { $gte: from, $lte: to }
    };
}

export function buildTelemetryHistoryDaysPipeline(deviceId, now = new Date()) {
    const oldestAvailable = new Date(now.getTime() - HISTORY_RETENTION_MS);
    return [
        { $match: { deviceId } },
        {
            $addFields: {
                normalizedRecordedAt: {
                    $convert: {
                        input: "$recordedAt",
                        to: "date",
                        onError: null,
                        onNull: null
                    }
                }
            }
        },
        { $match: { normalizedRecordedAt: { $gte: oldestAvailable } } },
        {
            $group: {
                _id: {
                    $dateToString: {
                        date: "$normalizedRecordedAt",
                        format: "%Y-%m-%d",
                        timezone: "UTC"
                    }
                }
            }
        },
        { $sort: { _id: -1 } }
    ];
}

export function isDuplicateMessageError(error) {
    if (typeof error !== "object" || error === null) {
        return false;
    }
    const mongoError = error;
    return mongoError.code === 11000 && mongoError.keyPattern?.messageId === 1;
}

export async function saveTelemetry(telemetry) {
    const recordedAt = new Date(telemetry.recordedAt);
    const truckNumber = telemetry.deviceId.split("-").at(-1) ?? telemetry.deviceId;
    const isNewer = {
        $cond: [
            { $eq: [{ $type: "$lastSeenAt" }, "missing"] },
            true,
            { $gt: [recordedAt, { $toDate: "$lastSeenAt" }] }
        ]
    };
    let updateResult;
    try {
        updateResult = await DeviceModel.updateOne(
            { _id: telemetry.deviceId, deletedAt: { $exists: false } },
            [{
                $set: {
                    name: { $ifNull: ["$name", `Truck ${truckNumber}`] },
                    imei: { $ifNull: ["$imei", telemetry.imei] },
                    lastSeenAt: {
                        $cond: [isNewer, recordedAt, { $toDate: "$lastSeenAt" }]
                    },
                    lastPosition: {
                        $cond: [
                            isNewer,
                            { type: "Point", coordinates: [telemetry.lng, telemetry.lat] },
                            "$lastPosition"
                        ]
                    },
                    speed: { $cond: [isNewer, telemetry.speed, "$speed"] },
                    heading: { $cond: [isNewer, telemetry.heading, "$heading"] },
                    ignition: { $cond: [isNewer, telemetry.ignition, "$ignition"] }
                }
            }
            ],
            { upsert: true }
        );
    } catch (error) {
        if (error?.code === 11000 &&
            await DeviceModel.exists({
                _id: telemetry.deviceId,
                deletedAt: { $exists: true }
            })) {
            return { deleted: true };
        }
        throw error;
    }
    if (updateResult.matchedCount === 0 && updateResult.upsertedCount === 0) {
        return { deleted: true };
    }
    await TelemetryModel.create({ ...telemetry, recordedAt });
    console.log(`Saved telemetry and updated device state for ${telemetry.deviceId}`);
}

export async function getTelemetryHistory(deviceId, from, to, skip, limit) {
    return TelemetryModel.aggregate([
        { $match: { deviceId } },
        {
            $addFields: {
                normalizedRecordedAt: {
                    $convert: {
                        input: "$recordedAt",
                        to: "date",
                        onError: null,
                        onNull: null
                    }
                }
            }
        },
        {
            $match: {
                normalizedRecordedAt: { $gte: from, $lte: to }
            }
        },
        { $sort: { normalizedRecordedAt: 1, _id: 1 } },
        { $skip: skip },
        { $limit: limit },
        { $set: { recordedAt: "$normalizedRecordedAt" } },
        { $unset: "normalizedRecordedAt" }
    ]);
}

export async function getTelemetryHistoryDays(deviceId) {
    const days = await TelemetryModel.aggregate(buildTelemetryHistoryDaysPipeline(deviceId));
    return days.map(({ _id }) => _id);
}
