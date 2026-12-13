import mongoose from "mongoose";

const GeofenceStateSchema = new mongoose.Schema({
    deviceId: { type: String, required: true },
    geofenceId: { type: mongoose.Schema.Types.ObjectId, required: true },
    inside: { type: Boolean, required: true },
    lastTelemetryAt: { type: Date, required: true },
    lastMessageId: { type: String, required: true },
    pendingEvent: {
        messageId: { type: String },
        geofenceName: { type: String },
        type: { type: String, enum: ["enter", "leave"] },
        lat: { type: Number },
        lng: { type: Number },
        occurredAt: { type: Date }
    }
}, { timestamps: true });

GeofenceStateSchema.index({ deviceId: 1, geofenceId: 1 }, { unique: true });

export const GeofenceStateModel = mongoose.models.GeofenceState ||
    mongoose.model("GeofenceState", GeofenceStateSchema);
