import { TelemetryModel } from "./telemetry.model.js";
import { DeviceModel } from "./device.model.js";

export function buildTelemetryHistoryFilter(deviceId, from, to) {
    return {
        deviceId,
        recordedAt: { $gte: from, $lte: to }
    };
}

export function buildTelemetryHistoryDaysPipeline(deviceId) {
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
        { $match: { normalizedRecordedAt: { $ne: null } } },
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

export async function migrateTimestampFields() {
    const telemetryResult = await TelemetryModel.updateMany({ recordedAt: { $type: "string" } }, [{ $set: { recordedAt: { $toDate: "$recordedAt" } } }]);
    const deviceResult = await DeviceModel.updateMany({ lastSeenAt: { $type: "string" } }, [{ $set: { lastSeenAt: { $toDate: "$lastSeenAt" } } }]);
    return { telemetry: telemetryResult.modifiedCount, devices: deviceResult.modifiedCount };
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
    await TelemetryModel.create({ ...telemetry, recordedAt });
    const truckNumber = telemetry.deviceId.split("-").at(-1) ?? telemetry.deviceId;
    const isNewer = {
        $cond: [
            { $eq: [{ $type: "$lastSeenAt" }, "missing"] },
            true,
            { $gt: [recordedAt, { $toDate: "$lastSeenAt" }] }
        ]
    };
    await DeviceModel.updateOne({ _id: telemetry.deviceId }, [
        {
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
    ], { upsert: true });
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

export async function getDevices() {
    return DeviceModel.find({}, { name: 1, lastPosition: 1, lastSeenAt: 1 })
        .sort({ _id: 1 })
        .lean();
}