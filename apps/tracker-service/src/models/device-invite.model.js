import mongoose from "mongoose";

const DeviceInviteSchema = new mongoose.Schema({
    _id: { type: String, required: true },
    ownerId: { type: mongoose.Schema.Types.ObjectId, ref: "User", required: true }
}, { timestamps: true });

export const DeviceInviteModel = mongoose.model("DeviceInvite", DeviceInviteSchema);
