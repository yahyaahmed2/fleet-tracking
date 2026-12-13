import mongoose from "mongoose";

const MONGO_URL = process.env.MONGO_URL ?? "mongodb://localhost:27017/fleet";

export function isMongoConnected() {
    return mongoose.connection.readyState === 1;
}

export async function connectMongo() {
    await mongoose.connect(MONGO_URL);
    console.log("Connected to MongoDB Host:", mongoose.connection.host);
    console.log("Connected to Database Name:", mongoose.connection.name);
    console.log("Tracker Service connected to MongoDB.");
}
