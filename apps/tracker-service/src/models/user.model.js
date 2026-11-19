import mongoose from "mongoose";

const UserSchema = new mongoose.Schema({
    email: { type: String, required: true, unique: true, lowercase: true, trim: true },
    passwordHash: { type: String, required: true, select: false },
    deviceIds: { type: [String], default: [] }
}, { timestamps: true });

export const UserModel = mongoose.model("User", UserSchema);
