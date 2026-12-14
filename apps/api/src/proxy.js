import { createServer, request as httpRequest } from "node:http";
import { Server } from "socket.io";

const USER_ENDPOINTS = /^\/api\/(?:auth(?:\/|\?|$)|admin\/users(?:\/|\?|$)|roles(?:\/|\?|$)|geofences?(?:\/|\?|$)|geofence-events(?:\/|\?|$))/;
const CHAT_ENDPOINTS = /^\/api\/(?:chat\/participants(?:\/|\?|$)|chats(?:\/|\?|$))/;
const HISTORY_ENDPOINT = /^\/api\/devices\/([^/]+)\/history(?:\/days)?$/;
const DEVICE_LIST_ENDPOINT = /^\/api\/devices\/?$/;
const DEVICE_ITEM_ENDPOINT = /^\/api\/devices\/([^/]+)$/;
const DEVICE_CREATE_ENDPOINT = /^\/api\/devices(?:\/simulate)?\/?$/;

async function getAccessContext(userBaseUrl, authorization) {
    if (typeof authorization !== "string" || !/^Bearer [^\s]+$/i.test(authorization)) {
        return {
            status: 401,
            body: { error: "Authentication is required." }
        };
    }

    const response = await fetch(new URL("/internal/access", userBaseUrl), {
        method: "POST",
        headers: { authorization }
    });
    const body = await response.json();
    if (!response.ok) {
        return { status: response.status, body };
    }
    if (typeof body?.data?.userId !== "string" ||
        typeof body.data.role !== "string" ||
        (body.data.deviceIds !== undefined &&
            (!Array.isArray(body.data.deviceIds) ||
                body.data.deviceIds.some((id) => typeof id !== "string")))) {
        throw new Error("User service returned an invalid access response.");
    }
    return { status: response.status, ...body.data };
}

function respondWithError(response, status, message) {
    response.writeHead(status, { "content-type": "application/json" });
    response.end(JSON.stringify({ error: message }));
}

function getCorsHeaders(request) {
    const origin = request.headers.origin;
    const allowedOrigins = (process.env.API_CORS_ORIGIN ?? "*")
        .split(",")
        .map((value) => value.trim());
    if (allowedOrigins.includes("*")) {
        return { "access-control-allow-origin": "*" };
    }
    if (origin && allowedOrigins.includes(origin)) {
        return {
            "access-control-allow-origin": origin,
            vary: "Origin"
        };
    }
    return {};
}

function handlePreflight(request, response) {
    response.writeHead(204, {
        ...getCorsHeaders(request),
        "access-control-allow-methods": "GET, HEAD, POST, PUT, PATCH, DELETE, OPTIONS",
        "access-control-allow-headers":
            request.headers["access-control-request-headers"] ?? "Authorization, Content-Type",
        "access-control-max-age": "86400"
    });
    response.end();
}

async function requestChat(chatBaseUrl, token, path, options = {}) {
    const response = await fetch(new URL(path, chatBaseUrl), {
        ...options,
        headers: {
            authorization: `Bearer ${token}`,
            ...(options.body && { "content-type": "application/json" })
        },
        signal: AbortSignal.timeout(10_000)
    });
    const payload = await response.json().catch(() => ({}));
    return { response, payload };
}

function createSocketServer(server, userBaseUrl, chatBaseUrl) {
    const io = new Server(server, {
        cors: { origin: process.env.SOCKET_CORS_ORIGIN ?? "*" }
    });
    io.use(async (socket, next) => {
        try {
            const access = await getAccessContext(
                userBaseUrl,
                `Bearer ${socket.handshake.auth?.token ?? ""}`
            );
            if (access.status !== 200 || !access.userId) {
                next(new Error(access.body?.error ?? "Authentication is required."));
                return;
            }
            socket.data.userRole = access.role;
            socket.data.deviceIds = access.deviceIds;
            next();
        } catch (error) {
            console.error("Socket authentication failed:", error);
            next(new Error("Authentication is unavailable."));
        }
    });
    io.on("connection", (socket) => {
        if (socket.data.userRole === "admin") {
            socket.join("admins");
        } else if (socket.data.userRole === "user") {
            socket.join("fleet");
        } else {
            for (const deviceId of socket.data.deviceIds ?? []) {
                socket.join(`device:${deviceId}`);
            }
        }

        socket.on("chat:join", async (chatId) => {
            if (typeof chatId !== "string" || !/^[a-f\d]{24}$/i.test(chatId)) {
                socket.emit("chat:error", "Invalid chat.");
                return;
            }
            try {
                const { response } = await requestChat(chatBaseUrl, socket.handshake.auth.token,
                    `/api/chats/${encodeURIComponent(chatId)}/messages?limit=1`);
                if (!response.ok) {
                    socket.emit("chat:error", response.status === 404 ? "Chat not found." : "Could not join chat.");
                    return;
                }
                await socket.join(`chat:${chatId}`);
            } catch (error) {
                console.error("Chat room authorization failed:", error);
                socket.emit("chat:error", "Chat service is unavailable.");
            }
        });

        socket.on("chat:send", async (payload = {}) => {
            const { chatId, content } = payload ?? {};
            if (typeof chatId !== "string" || !/^[a-f\d]{24}$/i.test(chatId)) {
                socket.emit("chat:error", "Invalid chat.");
                return;
            }
            try {
                const { response, payload: result } = await requestChat(chatBaseUrl, socket.handshake.auth.token,
                    `/api/chats/${encodeURIComponent(chatId)}/messages`,
                    { method: "POST", body: JSON.stringify({ content }) });
                if (!response.ok) {
                    socket.emit("chat:error", result.error ?? "Could not send message.");
                    return;
                }
                if (result?.data) {
                    await socket.join(`chat:${chatId}`);
                    io.to(`chat:${chatId}`).emit("chat:message", { chatId, message: result.data });
                }
            } catch (error) {
                console.error("Chat message request failed:", error);
                socket.emit("chat:error", "Chat service is unavailable.");
            }
        });
    });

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
    return io;
}

export function createApiServer(
    trackerServiceUrl = process.env.TRACKER_SERVICE_URL ?? "http://localhost:3001",
    userServiceUrl = process.env.USER_SERVICE_URL ?? "http://localhost:3002",
    chatServiceUrl = process.env.CHAT_SERVICE_URL ?? "http://localhost:3100"
) {
    const trackerBaseUrl = new URL(trackerServiceUrl);
    const userBaseUrl = new URL(userServiceUrl);
    const chatBaseUrl = new URL(chatServiceUrl);
    if (trackerBaseUrl.protocol !== "http:") {
        throw new Error("TRACKER_SERVICE_URL must use HTTP.");
    }
    if (userBaseUrl.protocol !== "http:") {
        throw new Error("USER_SERVICE_URL must use HTTP.");
    }
    if (chatBaseUrl.protocol !== "http:") {
        throw new Error("CHAT_SERVICE_URL must use HTTP.");
    }

    const server = createServer((request, response) => {
        for (const [name, value] of Object.entries(getCorsHeaders(request))) {
            response.setHeader(name, value);
        }
        if (request.method === "OPTIONS") {
            handlePreflight(request, response);
            return;
        }
        void proxyHttpRequest(request, response, trackerBaseUrl, userBaseUrl, chatBaseUrl, server.io);
    });
    server.io = createSocketServer(server, userBaseUrl, chatBaseUrl);
    return server;
}

async function proxyHttpRequest(request, response, trackerBaseUrl, userBaseUrl, chatBaseUrl, io) {
    const requestTarget = request.url ?? "/";
    if (!requestTarget.startsWith("/") || requestTarget.startsWith("//")) {
        respondWithError(response, 400, "Invalid request path.");
        return;
    }

    const requestUrl = new URL(requestTarget, trackerBaseUrl);
    const userRequest = USER_ENDPOINTS.test(requestUrl.pathname);
    const chatRequest = CHAT_ENDPOINTS.test(requestUrl.pathname);
    let targetBaseUrl = userRequest ? userBaseUrl : chatRequest ? chatBaseUrl : trackerBaseUrl;
    let access;

    const publicAuthRequest = /^\/api\/auth\/(?:signup|login)\/?$/.test(requestUrl.pathname);
    if (requestUrl.pathname.startsWith("/api/") && !publicAuthRequest) {
        try {
            access = await getAccessContext(userBaseUrl, request.headers.authorization);
        } catch (error) {
            console.error("User service access check failed:", error);
            respondWithError(response, 502, "User service is unavailable.");
            return;
        }
        if (access.status !== 200) {
            respondWithError(
                response,
                access.status,
                access.body?.error ?? "Authentication failed."
            );
            return;
        }

        const deviceIds = access.deviceIds ?? [];
        const isAdmin = access.role === "admin";
        const hasFullFleetReadAccess = isAdmin || access.role === "user";
        if (!userRequest && !chatRequest) {
            const isDeviceWrite =
                (request.method === "POST" && DEVICE_CREATE_ENDPOINT.test(requestUrl.pathname)) ||
                (["PUT", "PATCH", "DELETE"].includes(request.method) &&
                    DEVICE_ITEM_ENDPOINT.test(requestUrl.pathname));
            if (isDeviceWrite && !isAdmin) {
                respondWithError(response, 403, "Administrator access is required.");
                return;
            }

            const historyMatch = HISTORY_ENDPOINT.exec(requestUrl.pathname);
            if (historyMatch && !hasFullFleetReadAccess) {
                let deviceId;
                try {
                    deviceId = decodeURIComponent(historyMatch[1]);
                } catch {
                    respondWithError(response, 400, "Invalid device ID.");
                    return;
                }
                if (!deviceIds.includes(deviceId)) {
                    respondWithError(response, 404, "Device not found.");
                    return;
                }
            }

            const deviceMatch = DEVICE_ITEM_ENDPOINT.exec(requestUrl.pathname);
            if (deviceMatch &&
                request.method === "GET" &&
                !hasFullFleetReadAccess) {
                let deviceId;
                try {
                    deviceId = decodeURIComponent(deviceMatch[1]);
                } catch {
                    respondWithError(response, 400, "Invalid device ID.");
                    return;
                }
                if (!deviceIds.includes(deviceId)) {
                    respondWithError(response, 404, "Device not found.");
                    return;
                }
            }

            if (request.method === "GET" && DEVICE_LIST_ENDPOINT.test(requestUrl.pathname)) {
                requestUrl.searchParams.delete("deviceIds");
                if (!hasFullFleetReadAccess) {
                    for (const deviceId of deviceIds) {
                        requestUrl.searchParams.append("deviceIds", deviceId);
                    }
                    if (deviceIds.length === 0) {
                        requestUrl.searchParams.append("deviceIds", "");
                    }
                }
            }
        }
    }

    const target = new URL(requestUrl.pathname + requestUrl.search, targetBaseUrl);
    const headers = { ...request.headers, host: target.host };
    delete headers["x-user-id"];
    if (access) {
        headers["x-user-id"] = access.userId;
    }
    const proxyRequest = httpRequest(target, {
        method: request.method,
        headers
    }, (proxyResponse) => {
        const chatMessageMatch = request.method === "POST" && /^\/api\/chats\/([^/]+)\/messages\/?$/.exec(requestUrl.pathname);
        if (!chatMessageMatch || proxyResponse.statusCode < 200 || proxyResponse.statusCode >= 300) {
            response.writeHead(proxyResponse.statusCode, proxyResponse.headers);
            proxyResponse.pipe(response);
            return;
        }
        const chunks = [];
        proxyResponse.on("data", (chunk) => chunks.push(chunk));
        proxyResponse.on("end", () => {
            const body = Buffer.concat(chunks);
            try {
                const payload = JSON.parse(body.toString());
                const chatId = decodeURIComponent(chatMessageMatch[1]);
                if (payload?.data) {
                    io.to(`chat:${chatId}`).emit("chat:message", { chatId, message: payload.data });
                }
            } catch (error) {
                console.error("Could not relay saved chat message:", error);
            }
            response.writeHead(proxyResponse.statusCode, proxyResponse.headers);
            response.end(body);
        });
    });

    proxyRequest.on("error", (error) => {
        const serviceName = userRequest ? "User" : chatRequest ? "Chat" : "Tracker";
        console.error(`${serviceName} service request failed:`, error);
        if (response.headersSent) {
            response.destroy(error);
            return;
        }
        respondWithError(response, 502, `${serviceName} service is unavailable.`);
    });
    request.pipe(proxyRequest);
}
