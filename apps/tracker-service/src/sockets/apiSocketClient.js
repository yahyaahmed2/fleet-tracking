import { io } from "socket.io-client";

const apiServiceUrl = process.env.API_SERVICE_URL ?? "http://localhost:3000";
const serviceToken = process.env.TRACKER_API_SOCKET_TOKEN ||
    process.env.SIMULATOR_SERVICE_TOKEN;

let apiSocket;

export function connectApiSocket() {
    if (apiSocket) {
        return;
    }
    apiSocket = io(`${apiServiceUrl}/tracker`, {
        transports: ["websocket"],
        auth: { token: serviceToken }
    });
    apiSocket.on("connect_error", (error) => {
        console.error("API socket connection failed:", error.message);
    });
}

export async function broadcastTelemetryUpdate(telemetry) {
    apiSocket?.emit("telemetry:update", telemetry);
}

export async function broadcastGeofenceAlert(event) {
    apiSocket?.emit("geofence:alert", event);
}
