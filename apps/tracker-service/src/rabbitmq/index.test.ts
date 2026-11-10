import assert from "node:assert/strict";
import test from "node:test";
import type { ConfirmChannel, ConsumeMessage } from "amqplib";
import { createTelemetryMessageHandler } from "./index.js";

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

function makeMessage(content: string): ConsumeMessage {
  return {
    content: Buffer.from(content),
    fields: {} as ConsumeMessage["fields"],
    properties: {} as ConsumeMessage["properties"]
  };
}

function makeChannel() {
  const acknowledgements: ConsumeMessage[] = [];
  const negativeAcknowledgements: ConsumeMessage[] = [];
  const channel = {
    ack: (message: ConsumeMessage) => acknowledgements.push(message),
    nack: (message: ConsumeMessage) => negativeAcknowledgements.push(message)
  } as unknown as ConfirmChannel;

  return { channel, acknowledgements, negativeAcknowledgements };
}

test("persists and broadcasts a valid telemetry payload, then acknowledges it", async () => {
  const { channel, acknowledgements, negativeAcknowledgements } = makeChannel();
  const saved: unknown[] = [];
  const broadcast: unknown[] = [];
  const message = makeMessage(JSON.stringify(validPayload));
  const handler = createTelemetryMessageHandler(channel, {
    saveTelemetry: async (telemetry) => { saved.push(telemetry); },
    broadcastTelemetryUpdate: (telemetry) => { broadcast.push(telemetry); }
  });

  await handler(message);

  assert.deepEqual(saved, [validPayload]);
  assert.deepEqual(broadcast, [validPayload]);
  assert.deepEqual(acknowledgements, [message]);
  assert.deepEqual(negativeAcknowledgements, []);
});

test("dead-letters a schema-invalid payload and acknowledges it", async () => {
  const { channel, acknowledgements, negativeAcknowledgements } = makeChannel();
  const deadLetters: string[] = [];
  const message = makeMessage(JSON.stringify({ ...validPayload, speed: 251 }));
  const handler = createTelemetryMessageHandler(channel, {
    sendToDeadLetterQueue: async (_message, reason) => { deadLetters.push(reason); }
  });

  await handler(message);

  assert.deepEqual(deadLetters, ["schema-validation-failed"]);
  assert.deepEqual(acknowledgements, [message]);
  assert.deepEqual(negativeAcknowledgements, []);
});

test("acknowledges duplicate message IDs without broadcasting or requeueing", async () => {
  const { channel, acknowledgements, negativeAcknowledgements } = makeChannel();
  const message = makeMessage(JSON.stringify(validPayload));
  const broadcast: unknown[] = [];
  const handler = createTelemetryMessageHandler(channel, {
    saveTelemetry: async () => {
      throw { code: 11000, keyPattern: { messageId: 1 } };
    },
    broadcastTelemetryUpdate: (telemetry) => { broadcast.push(telemetry); }
  });

  await handler(message);

  assert.deepEqual(acknowledgements, [message]);
  assert.deepEqual(negativeAcknowledgements, []);
  assert.deepEqual(broadcast, []);
});