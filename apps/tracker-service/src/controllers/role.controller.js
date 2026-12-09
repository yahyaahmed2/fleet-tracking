import RoleModel from '../models/role.model.js';
import { DeviceModel } from "../models/device.model.js";
import { UserModel } from "../models/user.model.js";

export async function createNewRole(request, response) {
    try {
        const role = await RoleModel.create({
            name: request.body.name,
            users: request.body.users || [],
            devices: request.body.devices || [],
        });

        response.status(201).json({
            data: {
                role,
            }
        })

    } catch (error) {
        return response.status(500).json({
            error: "Failed to create new role."
        })
    }
}

export async function getAllRoles(_request, response) {
    try {
        const roles = await RoleModel.find({},
            { name: 1, users: 1, devices: 1 },
        ).sort({ name: 1 }).lean();

        const accountRoles = roles.filter((role) =>
            role.name === "admin" || role.name === "user"
        );
        if (accountRoles.length > 0) {
            const users = await UserModel.find(
                { role: { $in: accountRoles.map((role) => role._id) } },
                { _id: 1, role: 1 }
            ).lean();
            const usersByRole = new Map(
                accountRoles.map((role) => [role._id.toString(), []])
            );
            for (const user of users) {
                usersByRole.get(user.role.toString())?.push(user._id);
            }
            for (const role of accountRoles) {
                role.users = usersByRole.get(role._id.toString());
            }
        }

        return response.status(200).json({ data: { roles } });
    } catch (error) {
        console.error("Failed to fetch roles: ", error);
        response.status(500).json({ error: "Failed to fetch roles." });
    }
}

export async function deleteRole(request, response) {
    try {
        const result = await RoleModel.findOneAndDelete(
            { _id: request.params.id },
        );
        if (!result) {
            return response.status(404).json({
                error: "Role not found"
            });
        }
        response.json({
            message: "Role deleted successfully"
        });

    } catch (error) {
        console.error("Failed to delete role", error);
        response.status(500).json({ error: "Failed to delete role" });
    }
}

export async function assignDeviceToRole(request, response) {
    try {
        const { roleId, devices } = request.body || {};
        if (!roleId || !Array.isArray(devices) || devices.length === 0) {
            return response.status(400).json({
                error: "roleId and a non-empty devices array are required."
            });
        }

        const role = await RoleModel.findById(roleId, { _id: 1 }).lean();
        if (!role) {
            return response.status(404).json({ error: "Role not found." });
        }
        const deviceIds = [...new Set(devices)];
        const existingDevices = await DeviceModel.find(
            { _id: { $in: deviceIds } },
            { _id: 1 }
        ).lean();
        if (existingDevices.length !== deviceIds.length) {
            return response.status(404).json({ error: "One or more devices not found." });
        }
        await RoleModel.updateOne(
            { _id: role._id },
            { $addToSet: { devices: { $each: deviceIds } } }
        );
        return response.json({
            data: { roleId: role._id.toString(), devices: deviceIds }
        });
    } catch (error) {
        console.error("Failed to assign device to role:", error);
        response.status(500).json({ error: "Failed to assign device to role." });

    }
}

export async function assignUserToRole(request, response) {
    try {
        const { roleId, users } = request.body || {};
        if (!roleId || !Array.isArray(users) || users.length === 0) {
            return response.status(400).json({
                error: "roleId and a non-empty users array are required."
            });
        }

        const role = await RoleModel.findById(roleId, { _id: 1, name: 1 }).lean();
        if (!role) {
            return response.status(404).json({ error: "Role not found." });
        }
        const userIds = [...new Set(users)];
        const existingUsers = await UserModel.find(
            { _id: { $in: userIds } },
            { _id: 1 }
        ).lean();
        if (existingUsers.length !== userIds.length) {
            return response.status(404).json({ error: "One or more users not found." });
        }

        await UserModel.updateMany(
            { _id: { $in: userIds } },
            { $set: { role: role._id } }
        );

        await RoleModel.updateOne(
            { _id: role._id },
            { $addToSet: { users: { $each: userIds } } }
        );

        return response.json({
            data: { roleId: role._id.toString(), users: userIds }
        });
    } catch (error) {
        console.error("Failed to assign user to role:", error);
        return response.status(500).json({ error: "Failed to assign user to role." });
    }
}

export async function deleteVehicleFromRole(request, response) {
    try {
        const deviceId = request.params.id;
        const { roleId } = request.body;
        const device = await DeviceModel.findById(deviceId);
        if (!device) {
            response.status(404).json({ error: "Device not found" });
            return;
        }

        const updatedRole = await RoleModel.findByIdAndUpdate(request.body.roleId, {
            $pull: {
                devices: deviceId
            }
        },
     {returnDocument: 'after'}
    );
        if (!updatedRole) {
            response.status(404).json({ error: "updated role not found" });
            return;
        }

        response.status(200).json({
            message: "Successfully deleted vehicle from role",
            data: { updatedRole }
        });
    } catch (error) {
        console.error("Failed to delete device from role:", error);
        response.status(500).json({ error: "Failed to delete device from role." });

    }
}