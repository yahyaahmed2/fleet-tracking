import { Server } from "socket.io";
import { DeviceModel } from "../models/device.model.js";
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
            next();
        } catch (error) {
            next(error);
        }
    });
    socketServer.on("connection", (socket) => {
        console.log(`Socket client connected: ${socket.id}`);
        socket.join(userRoom(socket.data.userId));
        socket.on("disconnect", () => {
            console.log(`Socket client disconnected: ${socket.id}`);
        });
    });
}

function userRoom(userId) {
    return `user:${userId}`;
}

async function broadcastToDeviceOwner(deviceId, eventName, payload) {
    if (!socketServer) {
        return;
    }
    const device = await DeviceModel.findById(deviceId, { ownerId: 1 }).lean();
    if (device?.ownerId) {
        socketServer.to(userRoom(device.ownerId.toString())).emit(eventName, payload);
    }
}

export async function broadcastTelemetryUpdate(telemetry) {
    await broadcastToDeviceOwner(telemetry.deviceId, "telemetry:update", telemetry);
}

export async function broadcastGeofenceAlert(event) {
    await broadcastToDeviceOwner(event.deviceId, "geofence:alert", event);
}
