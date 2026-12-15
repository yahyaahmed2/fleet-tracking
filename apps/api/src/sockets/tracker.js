export function configureTrackerSocket(io) {
    const tracker = io.of("/tracker");
    const expectedToken = process.env.TRACKER_API_SOCKET_TOKEN ||
        process.env.SIMULATOR_SERVICE_TOKEN;
    tracker.use((socket, next) => {
        if (typeof expectedToken !== "string" ||
            expectedToken.length < 32 ||
            socket.handshake.auth?.token !== expectedToken) {
            next(new Error("Tracker service authentication failed."));
            return;
        }
        next();
    });
    tracker.on("connection", (socket) => {
        for (const eventName of ["telemetry:update", "geofence:alert"]) {
            socket.on(eventName, (payload) => {
                if (typeof payload?.deviceId !== "string" || payload.deviceId === "") {
                    return;
                }
                io.to("admins").emit(eventName, payload);
                io.to("fleet").emit(eventName, payload);
                io.to(`device:${payload.deviceId}`).emit(eventName, payload);
            });
        }
    });
}
