import assert from "node:assert/strict";
import { createServer, request as httpRequest } from "node:http";
import { once } from "node:events";
import test from "node:test";
import { createApiServer } from "./proxy.js";

function closeServer(server) {
    return new Promise((resolve) => {
        server.close(resolve);
        server.closeAllConnections();
    });
}

function trackSockets(server) {
    const sockets = new Set();
    server.on("connection", (socket) => {
        sockets.add(socket);
        socket.on("close", () => sockets.delete(socket));
    });
    return sockets;
}

test("forwards API requests, including query, authorization, and body", async (t) => {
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
            body: Buffer.concat(chunks).toString()
        }));
    });
    tracker.listen(0, "127.0.0.1");
    await once(tracker, "listening");

    const trackerAddress = tracker.address();
    const api = createApiServer(`http://127.0.0.1:${trackerAddress.port}`);
    api.listen(0, "127.0.0.1");
    await once(api, "listening");
    t.after(() => Promise.all([closeServer(api), closeServer(tracker)]));

    const apiAddress = api.address();
    const response = await fetch(`http://127.0.0.1:${apiAddress.port}/api/chats?limit=5`, {
        method: "POST",
        headers: {
            authorization: "Bearer test-token",
            "content-type": "application/json"
        },
        body: JSON.stringify({ participantId: "user-1" })
    });

    assert.equal(response.status, 201);
    assert.deepEqual(await response.json(), {
        method: "POST",
        url: "/api/chats?limit=5",
        authorization: "Bearer test-token",
        body: JSON.stringify({ participantId: "user-1" })
    });
});

test("proxies Socket.IO WebSocket upgrades to Tracker", async (t) => {
    const tracker = createServer();
    const trackerSockets = trackSockets(tracker);
    tracker.on("upgrade", (_request, socket) => {
        socket.write(
            "HTTP/1.1 101 Switching Protocols\r\nConnection: Upgrade\r\nUpgrade: websocket\r\n\r\n"
        );
        socket.on("data", (chunk) => socket.write(chunk));
    });
    tracker.listen(0, "127.0.0.1");
    await once(tracker, "listening");

    const trackerAddress = tracker.address();
    const api = createApiServer(`http://127.0.0.1:${trackerAddress.port}`);
    const apiSockets = trackSockets(api);
    api.listen(0, "127.0.0.1");
    await once(api, "listening");
    let clientSocket;
    t.after(async () => {
        clientSocket?.destroy();
        for (const trackedSocket of [...apiSockets, ...trackerSockets]) {
            trackedSocket.destroy();
        }
        await Promise.all([closeServer(api), closeServer(tracker)]);
    });

    const apiAddress = api.address();
    const clientRequest = httpRequest(
        `http://127.0.0.1:${apiAddress.port}/socket.io/?EIO=4&transport=websocket`,
        { headers: { connection: "Upgrade", upgrade: "websocket" } }
    );
    const upgrade = once(clientRequest, "upgrade");
    clientRequest.end();

    const [response, socket] = await upgrade;
    clientSocket = socket;
    assert.equal(response.statusCode, 101);

    socket.write("ping");
    const [message] = await once(socket, "data");
    assert.equal(message.toString(), "ping");
    socket.destroy();
    await once(socket, "close");
});
