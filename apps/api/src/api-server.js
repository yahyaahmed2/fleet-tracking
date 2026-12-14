import { createServer } from "node:http";
import { createSocketServer } from "./sockets/index.js";
import { proxyHttpRequest } from "./http-proxy.js";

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

function createServiceUrl(value, name) {
    const url = new URL(value);
    if (url.protocol !== "http:") {
        throw new Error(`${name} must use HTTP.`);
    }
    return url;
}

export function createApiServer(
    trackerServiceUrl = process.env.TRACKER_SERVICE_URL ?? "http://localhost:3001",
    userServiceUrl = process.env.USER_SERVICE_URL ?? "http://localhost:3002",
    chatServiceUrl = process.env.CHAT_SERVICE_URL ?? "http://localhost:3100"
) {
    const trackerBaseUrl = createServiceUrl(trackerServiceUrl, "TRACKER_SERVICE_URL");
    const userBaseUrl = createServiceUrl(userServiceUrl, "USER_SERVICE_URL");
    const chatBaseUrl = createServiceUrl(chatServiceUrl, "CHAT_SERVICE_URL");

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
