import mongoose from "mongoose";

const GeofenceSchema = new mongoose.Schema({
    name: { type: String, required: true, trim: true },
    type: { type: String, enum: ["circle", "polygon"], required: true },
    center: {
        lat: { type: Number },
        lng: { type: Number }
    },
    radiusMeters: { type: Number },
    coordinates: { type: [[Number]] },
    deviceIds: { type: [String], default: [] },
    active: { type: Boolean, default: true }
}, { timestamps: true });

export const GeofenceModel = mongoose.model("Geofence", GeofenceSchema);
