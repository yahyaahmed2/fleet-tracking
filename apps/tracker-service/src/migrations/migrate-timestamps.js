import mongoose from "mongoose";
import { connectMongo } from "../config/database.js";
import { DeviceModel } from "../models/device.model.js";
import { TelemetryModel } from "../models/telemetry.model.js";

async function migrateTimestampFields() {
    const telemetryResult = await TelemetryModel.updateMany({ recordedAt: { $type: "string" } }, [{ $set: { recordedAt: { $toDate: "$recordedAt" } } }]);
    const deviceResult = await DeviceModel.updateMany({ lastSeenAt: { $type: "string" } }, [{ $set: { lastSeenAt: { $toDate: "$lastSeenAt" } } }]);
    return { telemetry: telemetryResult.modifiedCount, devices: deviceResult.modifiedCount };
}

try {
    await connectMongo();
    const migrated = await migrateTimestampFields();
    console.log(`Migrated ${migrated.telemetry} telemetry timestamps and ${migrated.devices} device timestamps.`);
}
catch (error) {
    console.error("Failed to migrate timestamps:", error);
    process.exitCode = 1;
}
finally {
    await mongoose.disconnect();
}
