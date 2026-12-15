import mongoose from "mongoose";

const DeviceSchema = new mongoose.Schema({
    _id: { type: String, required: true },
    ownerId: { type: mongoose.Schema.Types.ObjectId, ref: "User", index: true },
    name: { type: String, required: true },
    imei: { type: String, required: true },
    plateNumber: { type: String, trim: true },
    lastSeenAt: { type: Date, required: true },
    lastPosition: {
        type: { type: String, enum: ["Point"], required: true },
        coordinates: { type: [Number], required: true }
    },
    speed: { type: Number, required: true },
    heading: { type: Number, required: true },
    ignition: { type: Boolean, required: true },
    deletedAt: { type: Date },
    role: { type: mongoose.Schema.Types.ObjectId }
}, { timestamps: true });

DeviceSchema.index({ lastPosition: "2dsphere" });

export const DeviceModel = mongoose.models.Device || mongoose.model("Device", DeviceSchema);
