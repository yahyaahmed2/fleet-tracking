import type { Server as HttpServer } from "node:http";
import { Server } from "socket.io";
import type { Telemetry } from "@fleet/shared";

export interface GeofenceAlertEvent {
  deviceId: string;
  geofenceId: string;
  geofenceName: string;
  transition: "enter" | "leave";
  recordedAt: string;
}

let socketServer: Server | undefined;

export function initializeSocketServer(httpServer: HttpServer): void {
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

export function broadcastTelemetryUpdate(telemetry: Telemetry): void {
  socketServer?.emit("telemetry:update", telemetry);
}

export function broadcastGeofenceAlert(event: GeofenceAlertEvent): void {
  socketServer?.emit("geofence:alert", event);
}