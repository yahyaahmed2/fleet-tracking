import mongoose from "mongoose";

export const ROLE_NAMES = Object.freeze(["user", "admin"]);

const RoleSchema = new mongoose.Schema({
    name: {
        type: String,
        required: true,
        unique: true,
        lowercase: true,
        trim: true,
        enum: ROLE_NAMES
    },
    description: {
        type: String,
        trim: true,
        maxlength: 200,
        default: ""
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
    if (!ROLE_NAMES.includes(name)) {
        return undefined;
    }
    return RoleModel.findOne({ name }).lean();
}
