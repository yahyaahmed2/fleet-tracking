import assert from "node:assert/strict";
import test from "node:test";
import { createChatProxyHandler } from "../controllers/chat-proxy.controller.js";
import { makeResponse } from "./test-utils.js";

test("forwards authenticated chat creation requests and returns the chat response", async () => {
    const request = {
        method: "POST",
        originalUrl: "/api/chats",
        body: { participantId: "507f1f77bcf86cd799439011" },
        get(name) {
            assert.equal(name, "authorization");
            return "Bearer user-token";
        }
    };
    const result = makeResponse();
    const handler = createChatProxyHandler(async (url, options) => {
        assert.equal(url, "http://localhost:3100/api/chats");
        assert.equal(options.method, "POST");
        assert.deepEqual(options.headers, {
            authorization: "Bearer user-token",
            "content-type": "application/json"
        });
        assert.deepEqual(JSON.parse(options.body), request.body);
        return {
            status: 201,
            json: async () => ({ data: { _id: "chat-1" } })
        };
    });

    await handler(request, result.response);

    assert.equal(result.statusCode, 201);
    assert.deepEqual(result.body, { data: { _id: "chat-1" } });
});

test("returns a gateway error when the chat service cannot be reached", async () => {
    const result = makeResponse();
    const originalConsoleError = console.error;
    console.error = () => undefined;

    try {
        const handler = createChatProxyHandler(async () => {
            throw new Error("Connection refused.");
        });
        await handler({
            method: "POST",
            originalUrl: "/api/chats",
            body: {},
            get: () => "Bearer user-token"
        }, result.response);

        assert.equal(result.statusCode, 502);
        assert.deepEqual(result.body, { error: "Chat service is unavailable." });
    } finally {
        console.error = originalConsoleError;
    }
});

test("forwards message history queries without changing the caller's pagination", async () => {
    const result = makeResponse();
    const handler = createChatProxyHandler(async (url, options) => {
        assert.equal(
            url,
            "http://localhost:3100/api/chats/chat-1/messages?page=2&limit=20"
        );
        assert.deepEqual(options, {
            method: "GET",
            headers: { authorization: "Bearer user-token" }
        });
        return {
            status: 200,
            json: async () => ({
                data: [{ _id: "message-1" }],
                pagination: { page: 2, limit: 20, hasMore: false }
            })
        };
    });

    await handler({
        method: "GET",
        originalUrl: "/api/chats/chat-1/messages?page=2&limit=20",
        get: () => "Bearer user-token"
    }, result.response);

    assert.equal(result.statusCode, 200);
    assert.deepEqual(result.body, {
        data: [{ _id: "message-1" }],
        pagination: { page: 2, limit: 20, hasMore: false }
    });
});

test("forwards authenticated message sends to the chat service", async () => {
    const request = {
        method: "POST",
        originalUrl: "/api/chats/chat-1/messages",
        body: { content: "Hello" }
    };
    const result = makeResponse();
    const handler = createChatProxyHandler(async (url, options) => {
        assert.equal(url, "http://localhost:3100/api/chats/chat-1/messages");
        assert.equal(options.method, "POST");
        assert.deepEqual(options.headers, {
            authorization: "Bearer user-token",
            "content-type": "application/json"
        });
        assert.deepEqual(JSON.parse(options.body), request.body);
        return {
            status: 201,
            json: async () => ({ data: { _id: "message-1", content: "Hello" } })
        };
    });

    await handler({
        ...request,
        get: () => "Bearer user-token"
    }, result.response);

    assert.equal(result.statusCode, 201);
    assert.deepEqual(result.body, {
        data: { _id: "message-1", content: "Hello" }
    });
});

test("forwards participant search through the authenticated chat proxy", async () => {
    const result = makeResponse();
    const handler = createChatProxyHandler(async (url, options) => {
        assert.equal(
            url,
            "http://localhost:3100/api/chat/participants?query=alex%40example.com"
        );
        assert.deepEqual(options, {
            method: "GET",
            headers: { authorization: "Bearer user-token" }
        });
        return {
            status: 200,
            json: async () => ({
                data: [{ id: "user-2", email: "alex@example.com" }]
            })
        };
    });

    await handler({
        method: "GET",
        originalUrl: "/api/chat/participants?query=alex%40example.com",
        get: () => "Bearer user-token"
    }, result.response);

    assert.equal(result.statusCode, 200);
    assert.deepEqual(result.body, {
        data: [{ id: "user-2", email: "alex@example.com" }]
    });
});
