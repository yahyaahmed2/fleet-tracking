import mongoose from "mongoose";
import { HISTORY_RETENTION_SECONDS } from "../utils/historyParams.constants.js";

const TelemetryDocSchema = new mongoose.Schema({
    messageId: { type: String, required: true, unique: true },
    deviceId: { type: String, required: true },
    imei: { type: String, required: true },
    recordedAt: { type: Date, required: true },
    lat: { type: Number, required: true },
    lng: { type: Number, required: true },
    speed: { type: Number, required: true },
    heading: { type: Number, required: true },
    ignition: { type: Boolean, required: true },
    battery: { type: Number, required: true }
}, { timestamps: true });

TelemetryDocSchema.index({ deviceId: 1, recordedAt: 1, _id: 1 });
TelemetryDocSchema.index({ recordedAt: 1 }, { expireAfterSeconds: HISTORY_RETENTION_SECONDS });

export const TelemetryModel = mongoose.model("Telemetry", TelemetryDocSchema);