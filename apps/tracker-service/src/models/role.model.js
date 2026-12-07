import mongoose from "mongoose";

export const ROLE_NAMES = Object.freeze(["user", "admin"]);

const RoleSchema = new mongoose.Schema({
    name: {
        type: String,
        required: true,
        unique: true,
        lowercase: true,
        trim: true
    },
    users: {
        type: [{ type: mongoose.Schema.Types.ObjectId, ref: "User" }],
        default: []
    },
    devices: {
        type: [{ type: mongoose.Schema.Types.ObjectId, ref: "Device" }],
        default: []
    }
}, { timestamps: true });

export const RoleModel = mongoose.models.Role || mongoose.model("Role", RoleSchema);
export default RoleModel;

export async function ensureDefaultRoles() {
    const roles = await Promise.all(ROLE_NAMES.map((name) =>
        RoleModel.findOneAndUpdate(
            { name },
            { $setOnInsert: { name } },
            { upsert: true, new: true, setDefaultsOnInsert: true }
        ).lean()
    ));
    return Object.fromEntries(roles.map((role) => [role.name, role]));
}

export async function getRoleByName(name) {
    if (typeof name !== "string" || name.trim() === "") {
        return undefined;
    }
    return RoleModel.findOne({ name: name.trim().toLowerCase() }).lean();
}
