import assert from "node:assert/strict";
import test from "node:test";
import { createTelemetryMessageHandler } from "../messaging/rabbitmq/handler.js";
const validPayload = {
    messageId: "3f1c2a9e-8b4d-4f7a-9c21-5e6d7a8b9c0d",
    deviceId: "TRK-0001",
    imei: "356938035643809",
    recordedAt: "2026-11-05T09:15:02Z",
    lat: 30.0444,
    lng: 31.2357,
    speed: 48,
    heading: 135,
    ignition: true,
    battery: 87
};
function makeMessage(content) {
    return {
        content: Buffer.from(content),
        fields: {},
        properties: {}
    };
}
function makeChannel() {
    const acknowledgements = [];
    const negativeAcknowledgements = [];
    const channel = {
        ack: (message) => acknowledgements.push(message),
        nack: (message) => negativeAcknowledgements.push(message)
    };
    return { channel, acknowledgements, negativeAcknowledgements };
}
test("persists and broadcasts a valid telemetry payload, then acknowledges it", async () => {
    const { channel, acknowledgements, negativeAcknowledgements } = makeChannel();
    const saved = [];
    const broadcast = [];
    const message = makeMessage(JSON.stringify(validPayload));
    const handler = createTelemetryMessageHandler(channel, {
        saveTelemetry: async (telemetry) => { saved.push(telemetry); },
        broadcastTelemetryUpdate: (telemetry) => { broadcast.push(telemetry); },
        evaluateGeofences: async () => []
    });

    test("acknowledges but does not publish telemetry for a deleted device", async () => {
        const { channel, acknowledgements, negativeAcknowledgements } = makeChannel();
        const broadcast = [];
        const message = makeMessage(JSON.stringify(validPayload));
        const handler = createTelemetryMessageHandler(channel, {
            saveTelemetry: async () => ({ deleted: true }),
            broadcastTelemetryUpdate: (telemetry) => { broadcast.push(telemetry); },
            evaluateGeofences: async () => []
        });
        await handler(message);
        assert.deepEqual(acknowledgements, [message]);
        assert.deepEqual(negativeAcknowledgements, []);
        assert.deepEqual(broadcast, []);
    });
    await handler(message);
    assert.deepEqual(saved, [validPayload]);
    assert.deepEqual(broadcast, [validPayload]);
    assert.deepEqual(acknowledgements, [message]);
    assert.deepEqual(negativeAcknowledgements, []);
});
test("dead-letters a schema-invalid payload and acknowledges it", async () => {
    const { channel, acknowledgements, negativeAcknowledgements } = makeChannel();
    const deadLetters = [];
    const message = makeMessage(JSON.stringify({ ...validPayload, speed: 251 }));
    const handler = createTelemetryMessageHandler(channel, {
        sendToDeadLetterQueue: async (_message, reason) => { deadLetters.push(reason); }
    });
    await handler(message);
    assert.deepEqual(deadLetters, ["schema-validation-failed"]);
    assert.deepEqual(acknowledgements, [message]);
    assert.deepEqual(negativeAcknowledgements, []);
});
test("dead-letters telemetry coordinates outside valid geographic ranges", async () => {
    const { channel, acknowledgements } = makeChannel();
    const deadLetters = [];
    const handler = createTelemetryMessageHandler(channel, {
        sendToDeadLetterQueue: async (_message, reason) => { deadLetters.push(reason); }
    });
    await handler(makeMessage(JSON.stringify({ ...validPayload, lat: 91 })));
    assert.deepEqual(deadLetters, ["schema-validation-failed"]);
    assert.equal(acknowledgements.length, 1);
});
test("acknowledges duplicate message IDs without broadcasting or requeueing", async () => {
    const { channel, acknowledgements, negativeAcknowledgements } = makeChannel();
    const message = makeMessage(JSON.stringify(validPayload));
    const broadcast = [];
    const handler = createTelemetryMessageHandler(channel, {
        saveTelemetry: async () => {
            throw { code: 11000, keyPattern: { messageId: 1 } };
        },
        broadcastTelemetryUpdate: (telemetry) => { broadcast.push(telemetry); },
        evaluateGeofences: async () => []
    });
    await handler(message);
    assert.deepEqual(acknowledgements, [message]);
    assert.deepEqual(negativeAcknowledgements, []);
    assert.deepEqual(broadcast, []);
});

test("evaluates geofences after persistence and broadcasts persisted transition alerts", async () => {
    const { channel, acknowledgements, negativeAcknowledgements } = makeChannel();
    const calls = [];
    const alert = { deviceId: validPayload.deviceId, type: "enter" };
    const message = makeMessage(JSON.stringify(validPayload));
    const handler = createTelemetryMessageHandler(channel, {
        saveTelemetry: async () => { calls.push("persist"); },
        evaluateGeofences: async (telemetry) => {
            calls.push(["evaluate", telemetry]);
            return [alert];
        },
        broadcastGeofenceAlert: (event) => { calls.push(["alert", event]); },
        broadcastTelemetryUpdate: () => { calls.push("telemetry"); }
    });
    await handler(message);
    assert.deepEqual(calls, [
        "persist",
        ["evaluate", validPayload],
        ["alert", alert],
        "telemetry"
    ]);
    assert.deepEqual(acknowledgements, [message]);
    assert.deepEqual(negativeAcknowledgements, []);
});

test("retries geofence evaluation when telemetry persistence reports an already-saved message", async () => {
    const { channel, acknowledgements, negativeAcknowledgements } = makeChannel();
    const alert = { type: "enter" };
    const broadcastAlerts = [];
    let evaluations = 0;
    let attempts = 0;
    const handler = createTelemetryMessageHandler(channel, {
        saveTelemetry: async () => {
            if (attempts > 0) {
                throw { code: 11000, keyPattern: { messageId: 1 } };
            }
            attempts += 1;
        },
        evaluateGeofences: async () => {
            evaluations += 1;
            if (evaluations === 1) {
                throw new Error("temporary geofence storage failure");
            }
            return [alert];
        },
        broadcastGeofenceAlert: (event) => { broadcastAlerts.push(event); }
    });
    const message = makeMessage(JSON.stringify(validPayload));
    await handler(message);
    assert.deepEqual(negativeAcknowledgements, [message]);
    await handler(message);
    assert.deepEqual(acknowledgements, [message]);
    assert.deepEqual(negativeAcknowledgements, [message]);
    assert.deepEqual(broadcastAlerts, [alert]);
});
