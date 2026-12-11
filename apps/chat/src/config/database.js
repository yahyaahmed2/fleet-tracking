import mongoose from "mongoose";

const MONGO_URL = process.env.MONGO_URL ?? "mongodb://localhost:27017/fleet";

export function isMongoConnected() {
    return mongoose.connection.readyState === 1;
}

export async function connectMongo() {
    await mongoose.connect(MONGO_URL);
    console.log("Chat service connected to MongoDB.");
}
