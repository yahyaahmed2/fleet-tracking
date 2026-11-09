import amqp from "amqplib";
import type { ConfirmChannel, ConsumeMessage } from "amqplib";
import express from "express";
import mongoose from "mongoose";
import { TelemetrySchema } from "@fleet/shared";

const RABBITMQ_URL = process.env.RABBITMQ_URL ?? "amqp://localhost:5672";
const MONGO_URL = process.env.MONGO_URL ?? "mongodb://localhost:27017/fleet";
const QUEUE_NAME = "telemetry_queue";
const DLQ_QUEUE_NAME = "telemetry_dead_letter_queue";
const PORT = Number(process.env.PORT ?? 3000);

let rabbitConnected = false;

const app = express();
app.get("/health", (_request, response) => {
  const mongoConnected = mongoose.connection.readyState === 1;
  const healthy = mongoConnected && rabbitConnected;

  response.status(healthy ? 200 : 503).json({
    status: healthy ? "ok" : "unhealthy",
    mongodb: mongoConnected ? "connected" : "disconnected",
    rabbitmq: rabbitConnected ? "connected" : "disconnected"
  });
});

app.listen(PORT, "0.0.0.0", () => {
  console.log(`Health endpoint listening on port ${PORT}`);
});

const TelemetryDocSchema = new mongoose.Schema(
  {
    messageId: { type: String, required: true, unique: true },
    deviceId: { type: String, required: true, index: true },
    imei: { type: String, required: true },
    recordedAt: { type: String, required: true },
    lat: { type: Number, required: true },
    lng: { type: Number, required: true },
    speed: { type: Number, required: true },
    heading: { type: Number, required: true },
    ignition: { type: Boolean, required: true },
    battery: { type: Number, required: true }
  },
  { timestamps: true }
);

const DeviceSchema = new mongoose.Schema(
  {
    _id: { type: String, required: true },
    name: { type: String, required: true },
    imei: { type: String, required: true },
    lastSeenAt: { type: String, required: true },
    lastPosition: {
      type: { type: String, enum: ["Point"], required: true },
      coordinates: { type: [Number], required: true }
    },
    speed: { type: Number, required: true },
    heading: { type: Number, required: true },
    ignition: { type: Boolean, required: true }
  },
  { timestamps: true }
);

DeviceSchema.index({ lastPosition: "2dsphere" });

const TelemetryModel = mongoose.model("Telemetry", TelemetryDocSchema);
const DeviceModel = mongoose.model("Device", DeviceSchema);

function isDuplicateMessageError(error: unknown): boolean {
  if (typeof error !== "object" || error === null) {
    return false;
  }

  const mongoError = error as { code?: number; keyPattern?: Record<string, number> };
  return mongoError.code === 11000 && mongoError.keyPattern?.messageId === 1;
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

async function startTracker() {
  try {
    await mongoose.connect(MONGO_URL);
    console.log("Connected to MongoDB Host:", mongoose.connection.host);
    console.log("Connected to Database Name:", mongoose.connection.name); console.log("Tracker Service connected to MongoDB.");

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

    await channel.consume(QUEUE_NAME, async (msg) => {
      if (msg === null) {
        return;
      }

      try {
        let rawData: unknown;
        try {
          rawData = JSON.parse(msg.content.toString());
        } catch (error) {
          console.error("Invalid JSON telemetry payload:", error);
          await sendToDeadLetterQueue(channel, msg, "invalid-json");
          channel.ack(msg);
          return;
        }

        const validationResult = TelemetrySchema.safeParse(rawData);

        if (!validationResult.success) {
          console.error("Invalid telemetry payload:", validationResult.error.format());
          await sendToDeadLetterQueue(channel, msg, "schema-validation-failed");
          channel.ack(msg);
          return;
        }

        const telemetry = validationResult.data;

        await TelemetryModel.create(telemetry);

        const truckNumber = telemetry.deviceId.split("-").at(-1) ?? telemetry.deviceId;

        await DeviceModel.findByIdAndUpdate(
          telemetry.deviceId,
          {
            _id: telemetry.deviceId,
            name: `Truck ${truckNumber}`,
            imei: telemetry.imei,
            lastSeenAt: telemetry.recordedAt,
            lastPosition: {
              type: "Point",
              coordinates: [telemetry.lng, telemetry.lat]
            },
            speed: telemetry.speed,
            heading: telemetry.heading,
            ignition: telemetry.ignition
          },
          { upsert: true, new: true, runValidators: true }
        );

        console.log(`Saved telemetry and updated device state for ${telemetry.deviceId}`);
        channel.ack(msg);
      } catch (err) {
        if (isDuplicateMessageError(err)) {
          console.warn("Duplicate telemetry message; acknowledging it.");
          channel.ack(msg);
          return;
        }

        console.error("Error processing message:", err);
        channel.nack(msg, false, true);
      }
    });
    rabbitConnected = true;
  } catch (error) {
    rabbitConnected = false;
    console.error("Tracker service error, retrying in 5s...", error);
    setTimeout(startTracker, 5000);
  }
}

startTracker();