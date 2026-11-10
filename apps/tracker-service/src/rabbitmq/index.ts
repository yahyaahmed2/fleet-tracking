import amqp from "amqplib";
import type { ConfirmChannel, ConsumeMessage } from "amqplib";
import { TelemetrySchema } from "@fleet/shared";
import { isDuplicateMessageError, saveTelemetry } from "../mongodb/index.js";
import { broadcastTelemetryUpdate } from "../sockets/index.js";

const RABBITMQ_URL = process.env.RABBITMQ_URL ?? "amqp://localhost:5672";
const QUEUE_NAME = "telemetry_queue";
const DLQ_QUEUE_NAME = "telemetry_dead_letter_queue";

let rabbitConnected = false;

export function isRabbitConnected(): boolean {
  return rabbitConnected;
}

export interface TelemetryMessageHandlerDependencies {
  saveTelemetry: typeof saveTelemetry;
  broadcastTelemetryUpdate: typeof broadcastTelemetryUpdate;
  isDuplicateMessageError: typeof isDuplicateMessageError;
  sendToDeadLetterQueue: (message: ConsumeMessage, reason: string) => Promise<void>;
}

function sendToDeadLetterQueue(
  channel: ConfirmChannel,
  message: ConsumeMessage,
  reason: string
): Promise<void> {
  return new Promise((resolve, reject) => {
    channel.sendToQueue(
      DLQ_QUEUE_NAME,
      message.content,
      {
        persistent: true,
        contentType: message.properties.contentType,
        contentEncoding: message.properties.contentEncoding,
        correlationId: message.properties.correlationId,
        messageId: message.properties.messageId,
        headers: {
          ...message.properties.headers,
          "x-dead-letter-reason": reason
        }
      },
      (error) => {
        if (error) {
          reject(error);
          return;
        }

        resolve();
      }
    );
  });
}

export async function startRabbitConsumer(): Promise<void> {
  const connection = await amqp.connect(RABBITMQ_URL);
  connection.on("close", () => {
    rabbitConnected = false;
  });
  connection.on("error", (error) => {
    console.error("RabbitMQ connection error:", error);
  });

  const channel = await connection.createConfirmChannel();
  channel.on("close", () => {
    rabbitConnected = false;
  });
  await channel.assertQueue(QUEUE_NAME, { durable: true });
  await channel.assertQueue(DLQ_QUEUE_NAME, { durable: true });
  channel.prefetch(1);

  console.log(`Waiting for telemetry messages in ${QUEUE_NAME}...`);

  await channel.consume(QUEUE_NAME, createTelemetryMessageHandler(channel));

  rabbitConnected = true;
}

export function createTelemetryMessageHandler(
  channel: ConfirmChannel,
  dependencies: Partial<TelemetryMessageHandlerDependencies> = {}
): (message: ConsumeMessage | null) => Promise<void> {
  const persistTelemetry = dependencies.saveTelemetry ?? saveTelemetry;
  const broadcastUpdate = dependencies.broadcastTelemetryUpdate ?? broadcastTelemetryUpdate;
  const isDuplicate = dependencies.isDuplicateMessageError ?? isDuplicateMessageError;
  const sendToDlq = dependencies.sendToDeadLetterQueue ?? ((message, reason) =>
    sendToDeadLetterQueue(channel, message, reason));

  return async (msg) => {
    if (msg === null) {
      return;
    }

    try {
      let rawData: unknown;
      try {
        rawData = JSON.parse(msg.content.toString());
      } catch (error) {
        console.error("Invalid JSON telemetry payload:", error);
        await sendToDlq(msg, "invalid-json");
        channel.ack(msg);
        return;
      }

      const validationResult = TelemetrySchema.safeParse(rawData);

      if (!validationResult.success) {
        console.error("Invalid telemetry payload:", validationResult.error.format());
        await sendToDlq(msg, "schema-validation-failed");
        channel.ack(msg);
        return;
      }

      await persistTelemetry(validationResult.data);
      broadcastUpdate(validationResult.data);
      channel.ack(msg);
    } catch (error) {
      if (isDuplicate(error)) {
        console.warn("Duplicate telemetry message; acknowledging it.");
        channel.ack(msg);
        return;
      }

      console.error("Error processing message:", error);
      channel.nack(msg, false, true);
    }
  };
}