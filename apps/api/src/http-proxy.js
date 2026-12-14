import { request as httpRequest } from "node:http";
import { createHash } from "node:crypto";
import { redisClient } from "./config/redis.js";

const USER_ENDPOINTS = /^\/api\/(?:auth(?:\/|\?|$)|admin\/users(?:\/|\?|$)|roles(?:\/|\?|$)|geofences?(?:\/|\?|$)|geofence-events(?:\/|\?|$))/;
const CHAT_ENDPOINTS = /^\/api\/(?:chat\/participants(?:\/|\?|$)|chats(?:\/|\?|$))/;
const HISTORY_ENDPOINT = /^\/api\/devices\/([^/]+)\/history(?:\/days)?$/;
const DEVICE_LIST_ENDPOINT = /^\/api\/devices\/?$/;
const DEVICE_ITEM_ENDPOINT = /^\/api\/devices\/([^/]+)$/;
const DEVICE_CREATE_ENDPOINT = /^\/api\/devices(?:\/simulate)?\/?$/;

export async function getAccessContext(userBaseUrl, authorization) {
    if (typeof authorization !== "string" || !/^Bearer [^\s]+$/i.test(authorization)) {
        return {
            status: 401,
            body: { error: "Authentication is required." }
        };
    }

    const cacheKey = `api:access:${createHash("sha256").update(authorization).digest("hex")}`;
    if (redisClient.isReady) {
        try {
            const cached = await redisClient.get(cacheKey);
            if (cached) {
                const access = JSON.parse(cached);
                if (access.status === 200 && typeof access.userId === "string" && typeof access.role === "string") {
                    return access;
                }
            }
        } catch (error) {
            console.error("API access cache read failed:", error);
        }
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
    const access = { status: response.status, ...body.data };
    if (redisClient.isReady) {
        try {
            await redisClient.set(cacheKey, JSON.stringify(access), { EX: 5 });
        } catch (error) {
            console.error("API access cache write failed:", error);
        }
    }
    return access;
}

function respondWithError(response, status, message) {
    response.writeHead(status, { "content-type": "application/json" });
    response.end(JSON.stringify({ error: message }));
}

export async function proxyHttpRequest(
    request,
    response,
    trackerBaseUrl,
    userBaseUrl,
    chatBaseUrl,
    io
) {
    const requestTarget = request.url ?? "/";
    if (!requestTarget.startsWith("/") || requestTarget.startsWith("//")) {
        respondWithError(response, 400, "Invalid request path.");
        return;
    }

    const requestUrl = new URL(requestTarget, trackerBaseUrl);
    const userRequest = USER_ENDPOINTS.test(requestUrl.pathname);
    const chatRequest = CHAT_ENDPOINTS.test(requestUrl.pathname);
    const targetBaseUrl = userRequest ? userBaseUrl : chatRequest ? chatBaseUrl : trackerBaseUrl;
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
