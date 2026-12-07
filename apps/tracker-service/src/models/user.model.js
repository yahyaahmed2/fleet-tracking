import mongoose from "mongoose";

const UserSchema = new mongoose.Schema({
    email: { 
        type: String, 
        required: true, 
        unique: true, 
        lowercase: true, 
        trim: true },

    passwordHash: { 
        type: String, 
        required: true, 
        select: false },

    role: {
        type: mongoose.Schema.Types.ObjectId,
        ref: "Role",
        required: true,
        index: true
    },
    deviceIds: { type: [String], default: [] }
}, { timestamps: true });

export const UserModel = mongoose.model("User", UserSchema);
