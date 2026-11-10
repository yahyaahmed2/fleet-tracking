import mongoose from "mongoose";
import { connectMongo, migrateTimestampFields } from "./index.js";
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
