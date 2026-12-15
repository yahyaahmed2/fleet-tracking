import assert from "node:assert/strict";
import test from "node:test";

import { configureClientSockets } from "./client.js";

test("chat:leave removes the socket from its chat room", async () => {
    const listeners = new Map();
    const leftRooms = [];
    let onConnection;
    const io = {
        use() {},
        on(event, listener) {
            if (event === "connection") onConnection = listener;
        }
    };
    const socket = {
        id: "socket-test",
        data: { userRole: "user", deviceIds: [] },
        handshake: { auth: { token: "test-token" } },
        onAny() {},
        onAnyOutgoing() {},
        on(event, listener) {
            listeners.set(event, listener);
        },
        join() {},
        async leave(room) {
            leftRooms.push(room);
        },
        emit() {}
    };
    configureClientSockets(io, "http://users", "http://chat");
    onConnection(socket);

    await listeners.get("chat:leave")("507f1f77bcf86cd799439011");

    assert.deepEqual(leftRooms, ["chat:507f1f77bcf86cd799439011"]);
});
