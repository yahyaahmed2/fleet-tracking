import { createClient } from "redis";

const REDIS_URL = process.env.REDIS_URL ?? "redis://localhost:6379";

export const redisClient = createClient({
    url: REDIS_URL,
    socket: {
        reconnectStrategy: (retries) => Math.min((retries + 1) * 250, 5000)
    }
});

redisClient.on("error", (error) => {
    console.error("Redis client error:", error);
});

export async function connectRedis() {
    if (!redisClient.isOpen) {
        await redisClient.connect();
    }
}

export function isRedisConnected() {
    return redisClient.isReady;
}
