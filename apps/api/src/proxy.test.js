import assert from "node:assert/strict";
import { createServer } from "node:http";
import { once } from "node:events";
import { io as createSocketClient } from "socket.io-client";
import test from "node:test";
import { createApiServer } from "./api-server.js";

function closeServer(server) {
    return new Promise((resolve) => {
        if (server.io) {
            server.io.close(resolve);
            return;
        }
        server.close(resolve);
        server.closeAllConnections();
    });
}

function createUserService() {
    return createServer((request, response) => {
        if (request.url === "/internal/access") {
            const token = request.headers.authorization;
            const access = token === "Bearer admin-token"
                ? { userId: "admin-1", role: "admin" }
                : token === "Bearer user-two"
                    ? { userId: "user-2", role: "user", deviceIds: ["TRK-2"] }
                    : { userId: "user-1", role: "user", deviceIds: ["TRK-1"] };
            response.writeHead(200, { "content-type": "application/json" });
            response.end(JSON.stringify({ data: access }));
            return;
        }
        response.end(`user:${request.url}`);
    });
}

test("forwards authenticated requests and adds User Service access context", async (t) => {
    const tracker = createServer(async (request, response) => {
        const chunks = [];
        for await (const chunk of request) {
            chunks.push(chunk);
        }
        response.writeHead(201, { "content-type": "application/json" });
        response.end(JSON.stringify({
            method: request.method,
            url: request.url,
            authorization: request.headers.authorization,
            userId: request.headers["x-user-id"],
            body: Buffer.concat(chunks).toString()
        }));
    });
    const user = createUserService();
    tracker.listen(0, "127.0.0.1");
    user.listen(0, "127.0.0.1");
    await Promise.all([once(tracker, "listening"), once(user, "listening")]);

    const api = createApiServer(
        `http://127.0.0.1:${tracker.address().port}`,
        `http://127.0.0.1:${user.address().port}`
    );
    api.listen(0, "127.0.0.1");
    await once(api, "listening");
    t.after(() => Promise.all([closeServer(api), closeServer(user), closeServer(tracker)]));

    const response = await fetch(
        `http://127.0.0.1:${api.address().port}/api/devices?limit=5`,
        {
            method: "POST",
            headers: {
                authorization: "Bearer admin-token",
                "content-type": "application/json"
            },
            body: JSON.stringify({ participantId: "user-1" })
        }
    );

    assert.equal(response.status, 201);
    assert.deepEqual(await response.json(), {
        method: "POST",
        url: "/api/devices?limit=5",
        authorization: "Bearer admin-token",
        userId: "admin-1",
        body: JSON.stringify({ participantId: "user-1" })
    });
});

test("answers browser preflight requests without requiring a bearer token", async (t) => {
    const api = createApiServer("http://127.0.0.1:1", "http://127.0.0.1:2");
    api.listen(0, "127.0.0.1");
    await once(api, "listening");
    t.after(() => closeServer(api));

    const response = await fetch(
        `http://127.0.0.1:${api.address().port}/api/devices/TRK-1`,
        {
            method: "OPTIONS",
            headers: {
                origin: "http://localhost:8080",
                "access-control-request-method": "PATCH",
                "access-control-request-headers": "authorization,content-type"
            }
        }
    );

    assert.equal(response.status, 204);
    assert.equal(response.headers.get("access-control-allow-origin"), "*");
    assert.match(response.headers.get("access-control-allow-methods"), /PATCH/);
    assert.equal(
        response.headers.get("access-control-allow-headers"),
        "authorization,content-type"
    );
});

test("routes user endpoints to User and filters Tracker device lists", async (t) => {
    const user = createUserService();
    const chat = createServer((request, response) => {
        response.end(`chat:${request.url}`);
    });
    const tracker = createServer((request, response) => {
        response.end(`tracker:${request.url}`);
    });
    user.listen(0, "127.0.0.1");
    chat.listen(0, "127.0.0.1");
    tracker.listen(0, "127.0.0.1");
    await Promise.all([
        once(user, "listening"),
        once(chat, "listening"),
        once(tracker, "listening")
    ]);

    const api = createApiServer(
        `http://127.0.0.1:${tracker.address().port}`,
        `http://127.0.0.1:${user.address().port}`,
        `http://127.0.0.1:${chat.address().port}`
    );
    api.listen(0, "127.0.0.1");
    await once(api, "listening");
    t.after(() => Promise.all([
        closeServer(api),
        closeServer(user),
        closeServer(chat),
        closeServer(tracker)
    ]));

    const apiUrl = `http://127.0.0.1:${api.address().port}`;
    for (const [path, expected] of [
        ["/api/auth/login", "user:/api/auth/login"],
        ["/api/admin/users", "user:/api/admin/users"],
        ["/api/roles/assign-users", "user:/api/roles/assign-users"],
        ["/api/geofences?limit=5", "user:/api/geofences?limit=5"],
        ["/api/chats?limit=5", "chat:/api/chats?limit=5"]
    ]) {
        const response = await fetch(`${apiUrl}${path}`, {
            headers: { authorization: "Bearer user-one" }
        });
        assert.equal(await response.text(), expected);
    }

    const deviceResponse = await fetch(`${apiUrl}/api/devices`, {
        headers: { authorization: "Bearer user-one" }
    });
    assert.equal(await deviceResponse.text(), "tracker:/api/devices");

    const accessibleDevice = await fetch(`${apiUrl}/api/devices/TRK-1`, {
        headers: { authorization: "Bearer user-one" }
    });
    assert.equal(await accessibleDevice.text(), "tracker:/api/devices/TRK-1");

    const otherDevice = await fetch(`${apiUrl}/api/devices/TRK-2`, {
        headers: { authorization: "Bearer user-one" }
    });
    assert.equal(await otherDevice.text(), "tracker:/api/devices/TRK-2");

    const accessibleHistory = await fetch(`${apiUrl}/api/devices/TRK-2/history`, {
        headers: { authorization: "Bearer user-one" }
    });
    assert.equal(await accessibleHistory.text(), "tracker:/api/devices/TRK-2/history");

    const deniedDevice = await fetch(`${apiUrl}/api/devices/TRK-2`, {
        method: "DELETE",
        headers: { authorization: "Bearer user-one" }
    });
    assert.equal(deniedDevice.status, 403);

    const deniedCreate = await fetch(`${apiUrl}/api/devices`, {
        method: "POST",
        headers: {
            authorization: "Bearer user-one",
            "content-type": "application/json"
        },
        body: JSON.stringify({ deviceId: "TRK-3" })
    });
    assert.equal(deniedCreate.status, 403);

    const deniedSimulation = await fetch(`${apiUrl}/api/devices/simulate`, {
        method: "POST",
        headers: {
            authorization: "Bearer user-one",
            "content-type": "application/json"
        },
        body: JSON.stringify({ deviceId: "TRK-3" })
    });
    assert.equal(deniedSimulation.status, 403);
});

test("relays Tracker telemetry to all fixed-role users and admins", async (t) => {
    const originalSocketToken = process.env.TRACKER_API_SOCKET_TOKEN;
    process.env.TRACKER_API_SOCKET_TOKEN = "test-internal-socket-token-with-32-bytes";
    const user = createUserService();
    user.listen(0, "127.0.0.1");
    await once(user, "listening");

    const api = createApiServer(
        "http://127.0.0.1:1",
        `http://127.0.0.1:${user.address().port}`
    );
    api.listen(0, "127.0.0.1");
    await once(api, "listening");
    const apiUrl = `http://127.0.0.1:${api.address().port}`;
    const userOne = createSocketClient(apiUrl, {
        transports: ["websocket"],
        reconnection: false,
        auth: { token: "user-one" }
    });
    const userTwo = createSocketClient(apiUrl, {
        transports: ["websocket"],
        reconnection: false,
        auth: { token: "user-two" }
    });
    const admin = createSocketClient(apiUrl, {
        transports: ["websocket"],
        reconnection: false,
        auth: { token: "admin-token" }
    });
    const tracker = createSocketClient(`${apiUrl}/tracker`, {
        transports: ["websocket"],
        reconnection: false,
        auth: { token: process.env.TRACKER_API_SOCKET_TOKEN }
    });
    t.after(async () => {
        userOne.disconnect();
        userTwo.disconnect();
        admin.disconnect();
        tracker.disconnect();
        await Promise.all([closeServer(api), closeServer(user)]);
        if (originalSocketToken === undefined) {
            delete process.env.TRACKER_API_SOCKET_TOKEN;
        } else {
            process.env.TRACKER_API_SOCKET_TOKEN = originalSocketToken;
        }
    });

    await Promise.all([
        once(userOne, "connect"),
        once(userTwo, "connect"),
        once(admin, "connect"),
        once(tracker, "connect")
    ]);
    const userOneUpdate = once(userOne, "telemetry:update");
    const userTwoUpdate = once(userTwo, "telemetry:update");
    const adminUpdate = once(admin, "telemetry:update");

    tracker.emit("telemetry:update", { deviceId: "TRK-1", lat: 30, lng: 31 });
    const [update] = await userOneUpdate;
    assert.equal(update.deviceId, "TRK-1");
    const [userTwoTelemetry] = await userTwoUpdate;
    assert.equal(userTwoTelemetry.deviceId, "TRK-1");
    const [adminTelemetry] = await adminUpdate;
    assert.equal(adminTelemetry.deviceId, "TRK-1");
});
