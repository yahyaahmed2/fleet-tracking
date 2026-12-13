import assert from "node:assert/strict";
import test from "node:test";
import { createSimulatorAuthentication } from "../middleware/simulator-authentication.js";

function createResponse() {
    return {
        statusCode: undefined,
        body: undefined,
        status(statusCode) {
            this.statusCode = statusCode;
            return this;
        },
        json(body) {
            this.body = body;
            return this;
        }
    };
}

test("requires a configured, matching simulator service token", () => {
    const response = createResponse();
    let nextCalled = false;
    const authenticate = createSimulatorAuthentication(() => "a".repeat(32));

    authenticate(
        { get: () => "Bearer wrong-token" },
        response,
        () => { nextCalled = true; }
    );

    assert.equal(response.statusCode, 401);
    assert.equal(nextCalled, false);
});

test("allows a simulator request with the configured service token", () => {
    const token = "simulator-service-token-that-is-long-enough";
    const response = createResponse();
    let nextCalled = false;
    const authenticate = createSimulatorAuthentication(() => token);

    authenticate(
        { get: () => `Bearer ${token}` },
        response,
        () => { nextCalled = true; }
    );

    assert.equal(nextCalled, true);
    assert.equal(response.statusCode, undefined);
});

test("fails closed when the simulator service token is not configured", () => {
    const response = createResponse();
    let nextCalled = false;
    const authenticate = createSimulatorAuthentication(() => undefined);

    authenticate(
        { get: () => "Bearer anything" },
        response,
        () => { nextCalled = true; }
    );

    assert.equal(response.statusCode, 503);
    assert.equal(nextCalled, false);
});
