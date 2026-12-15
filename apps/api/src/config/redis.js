import { createClient } from "redis";
import { createAdapter } from "@socket.io/redis-adapter";

const url = process.env.REDIS_URL ?? "redis://localhost:6379";
export const redisClient = createClient({ url });
export const socketPubClient = createClient({ url });
export const socketSubClient = socketPubClient.duplicate();

for (const client of [redisClient, socketPubClient, socketSubClient]) {
    client.on("error", (error) => console.error("API Redis error:", error));
}

export async function connectApiRedis(io) {
    await Promise.all([
        redisClient.connect(),
        socketPubClient.connect(),
        socketSubClient.connect()
    ]);
    
    io.adapter(createAdapter(socketPubClient, socketSubClient));
}
