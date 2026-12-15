import mongoose from "mongoose";

const GeofenceEventSchema = new mongoose.Schema({
    messageId: { type: String, required: true },
    deviceId: { type: String, required: true },
    geofenceId: { type: mongoose.Schema.Types.ObjectId, required: true },
    geofenceName: { type: String, required: true },
    type: { type: String, enum: ["enter", "leave"], required: true },
    lat: { type: Number, required: true },
    lng: { type: Number, required: true },
    occurredAt: { type: Date, required: true }
}, { timestamps: true });

GeofenceEventSchema.index({ messageId: 1, geofenceId: 1 }, { unique: true });
GeofenceEventSchema.index({ deviceId: 1, occurredAt: -1 });
GeofenceEventSchema.index({ geofenceId: 1, occurredAt: -1 });

export const GeofenceEventModel = mongoose.models.GeofenceEvent ||
    mongoose.model("GeofenceEvent", GeofenceEventSchema);
