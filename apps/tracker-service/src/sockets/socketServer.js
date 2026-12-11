import { Server } from "socket.io";
import { DeviceModel } from "../models/device.model.js";
import RoleModel from "../models/role.model.js";
import { verifyAccessToken } from "../services/auth-token.service.js";

let socketServer;
export function initializeSocketServer(httpServer) {
    socketServer = new Server(httpServer, {
        cors: {
            origin: process.env.SOCKET_CORS_ORIGIN ?? "*"
        }
    });
    socketServer.use((socket, next) => {
        try {
            const user = verifyAccessToken(socket.handshake.auth?.token);
            if (!user) {
                next(new Error("Authentication is required."));
                return;
            }
            socket.data.userId = user.id;
            socket.data.userRole = user.role;
            next();
        } catch (error) {
            next(error);
        }
    });
    socketServer.on("connection", (socket) => {
        console.log(`Socket client connected: ${socket.id}`);
        socket.join(socket.data.userRole === "admin" ? adminRoom() : userRoom(socket.data.userId));
        socket.on("disconnect", () => {
            console.log(`Socket client disconnected: ${socket.id}`);
        });
    });
}

function userRoom(userId) {
    return `user:${userId}`;
}

function adminRoom() {
    return "admins";
}

async function broadcastToDeviceOwner(deviceId, eventName, payload) {
    if (!socketServer) {
        return;
    }
    const [device, roles] = await Promise.all([
        DeviceModel.findById(deviceId, { _id: 1 }).lean(),
        RoleModel.find(
            {
                devices: deviceId,
                name: { $nin: ["admin", "user"] }
            },
            { users: 1 }
        ).lean()
    ]);
    const userIds = new Set(
        roles.flatMap((role) => (role.users ?? []).map((userId) => userId.toString()))
    );
    if (device) {
        socketServer.to(adminRoom()).emit(eventName, payload);
    }
    for (const userId of userIds) {
        socketServer.to(userRoom(userId)).emit(eventName, payload);
    }
}

export async function broadcastTelemetryUpdate(telemetry) {
    await broadcastToDeviceOwner(telemetry.deviceId, "telemetry:update", telemetry);
}

export async function broadcastGeofenceAlert(event) {
    await broadcastToDeviceOwner(event.deviceId, "geofence:alert", event);
}
