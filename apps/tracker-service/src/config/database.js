import mongoose from "mongoose";
import { ensureDefaultRoles, getRoleByName } from "../models/role.model.js";

const MONGO_URL = process.env.MONGO_URL ?? "mongodb://localhost:27017/fleet";

export function isMongoConnected() {
    return mongoose.connection.readyState === 1;
}

async function migrateLegacyUserRoles() {
    const users = mongoose.connection.collection("users");
    const legacyUsers = await users.find(
        { role: { $type: "string" } },
        { projection: { _id: 1, role: 1 } }
    ).toArray();
    if (legacyUsers.length === 0) {
        return;
    }

    const roleIds = {};
    for (const name of ["user", "admin"]) {
        const role = await getRoleByName(name);
        if (role) {
            roleIds[name] = role._id;
        }
    }

    const operations = [];
    for (const user of legacyUsers) {
        const roleId = roleIds[user.role];
        if (roleId) {
            operations.push({
                updateOne: {
                    filter: { _id: user._id },
                    update: { $set: { role: roleId } }
                }
            });
        }
    }
    if (operations.length > 0) {
        await users.bulkWrite(operations);
    }
}

export async function connectMongo() {
    await mongoose.connect(MONGO_URL);
    await ensureDefaultRoles();
    await migrateLegacyUserRoles();
    console.log("Connected to MongoDB Host:", mongoose.connection.host);
    console.log("Connected to Database Name:", mongoose.connection.name);
    console.log("Tracker Service connected to MongoDB.");
}