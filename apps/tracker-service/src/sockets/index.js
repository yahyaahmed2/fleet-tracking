import { Server } from "socket.io";
let socketServer;
export function initializeSocketServer(httpServer) {
    socketServer = new Server(httpServer, {
        cors: {
            origin: process.env.SOCKET_CORS_ORIGIN ?? "*"
        }
    });
    socketServer.on("connection", (socket) => {
        console.log(`Socket client connected: ${socket.id}`);
        socket.on("disconnect", () => {
            console.log(`Socket client disconnected: ${socket.id}`);
        });
    });
}
export function broadcastTelemetryUpdate(telemetry) {
    socketServer?.emit("telemetry:update", telemetry);
}
export function broadcastGeofenceAlert(event) {
    socketServer?.emit("geofence:alert", event);
}
