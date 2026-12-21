import { Server } from "socket.io";
import { configureClientSockets } from "./client.js";
import { configureTrackerSocket } from "./tracker.js";

export function createSocketServer(server, userBaseUrl, chatBaseUrl) {
    const io = new Server(server, {
        cors: { origin: process.env.SOCKET_CORS_ORIGIN ?? "*" }
    });
    configureClientSockets(io, userBaseUrl, chatBaseUrl);
    configureTrackerSocket(io);
    return io;
}
