import mongoose from "mongoose";
import { TelemetrySchema } from "@fleet/shared";

const MONGO_URL = process.env.MONGO_URL ?? "mongodb://localhost:27017/fleet";

const TelemetryDocSchema = new mongoose.Schema(
  {
    messageId: { type: String, required: true, unique: true },
    deviceId: { type: String, required: true },
    imei: { type: String, required: true },
    recordedAt: { type: Date, required: true },
    lat: { type: Number, required: true },
    lng: { type: Number, required: true },
    speed: { type: Number, required: true },
    heading: { type: Number, required: true },
    ignition: { type: Boolean, required: true },
    battery: { type: Number, required: true }
  },
  { timestamps: true }
);

TelemetryDocSchema.index({ deviceId: 1, recordedAt: 1, _id: 1 });

const DeviceSchema = new mongoose.Schema(
  {
    _id: { type: String, required: true },
    name: { type: String, required: true },
    imei: { type: String, required: true },
    lastSeenAt: { type: Date, required: true },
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

export interface TelemetryHistoryFilter {
  deviceId: string;
  recordedAt: { $gte: Date; $lte: Date };
}

export function buildTelemetryHistoryFilter(
  deviceId: string,
  from: Date,
  to: Date
): TelemetryHistoryFilter {
  return {
    deviceId,
    recordedAt: { $gte: from, $lte: to }
  };
}

export function isMongoConnected(): boolean {
  return mongoose.connection.readyState === 1;
}

export async function connectMongo(): Promise<void> {
  await mongoose.connect(MONGO_URL);
  console.log("Connected to MongoDB Host:", mongoose.connection.host);
  console.log("Connected to Database Name:", mongoose.connection.name);
  console.log("Tracker Service connected to MongoDB.");
}

export async function migrateTimestampFields(): Promise<{ telemetry: number; devices: number }> {
  const telemetryResult = await TelemetryModel.updateMany(
    { recordedAt: { $type: "string" } },
    [{ $set: { recordedAt: { $toDate: "$recordedAt" } } }]
  );
  const deviceResult = await DeviceModel.updateMany(
    { lastSeenAt: { $type: "string" } },
    [{ $set: { lastSeenAt: { $toDate: "$lastSeenAt" } } }]
  );

  return { telemetry: telemetryResult.modifiedCount, devices: deviceResult.modifiedCount };
}

export function isDuplicateMessageError(error: unknown): boolean {
  if (typeof error !== "object" || error === null) {
    return false;
  }

  const mongoError = error as { code?: number; keyPattern?: Record<string, number> };
  return mongoError.code === 11000 && mongoError.keyPattern?.messageId === 1;
}

export async function saveTelemetry(telemetry: ReturnType<typeof TelemetrySchema.parse>): Promise<void> {
  const recordedAt = new Date(telemetry.recordedAt);
  await TelemetryModel.create({ ...telemetry, recordedAt });

  const truckNumber = telemetry.deviceId.split("-").at(-1) ?? telemetry.deviceId;
  const isNewer = {
    $cond: [
      { $eq: [{ $type: "$lastSeenAt" }, "missing"] },
      true,
      { $gt: [recordedAt, { $toDate: "$lastSeenAt" }] }
    ]
  };

  await DeviceModel.updateOne(
    { _id: telemetry.deviceId },
    [
      {
        $set: {
          name: `Truck ${truckNumber}`,
          imei: telemetry.imei,
          lastSeenAt: {
            $cond: [isNewer, recordedAt, { $toDate: "$lastSeenAt" }]
          },
          lastPosition: {
            $cond: [
              isNewer,
              { type: "Point", coordinates: [telemetry.lng, telemetry.lat] },
              "$lastPosition"
            ]
          },
          speed: { $cond: [isNewer, telemetry.speed, "$speed"] },
          heading: { $cond: [isNewer, telemetry.heading, "$heading"] },
          ignition: { $cond: [isNewer, telemetry.ignition, "$ignition"] }
        }
      }
    ],
    { upsert: true }
  );

  console.log(`Saved telemetry and updated device state for ${telemetry.deviceId}`);
}

export async function getTelemetryHistory(
  deviceId: string,
  from: Date,
  to: Date,
  skip: number,
  limit: number
) {
  return TelemetryModel.find(buildTelemetryHistoryFilter(deviceId, from, to))
    .sort({ recordedAt: 1, _id: 1 })
    .skip(skip)
    .limit(limit)
    .lean();
}

export async function getDevices() {
  return DeviceModel.find({}, { name: 1, lastPosition: 1, lastSeenAt: 1 })
    .sort({ _id: 1 })
    .lean();
}