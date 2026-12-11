import assert from "node:assert/strict";
import test from "node:test";
import { createChatProxyHandler } from "../controllers/chat-proxy.controller.js";
import { makeResponse } from "./test-utils.js";

test("forwards authenticated chat creation requests and returns the chat response", async () => {
    const request = {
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
            body: {},
            get: () => "Bearer user-token"
        }, result.response);

        assert.equal(result.statusCode, 502);
        assert.deepEqual(result.body, { error: "Chat service is unavailable." });
    } finally {
        console.error = originalConsoleError;
    }
});
