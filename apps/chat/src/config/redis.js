import { createClient } from "redis";

const REDIS_URL = process.env.REDIS_URL ?? "redis://localhost:6379";

export const pubClient = createClient({ url: REDIS_URL });
export const subClient = pubClient.duplicate();

for (const client of [pubClient, subClient]) {
    client.on("error", (error) => {
        console.error("Chat Redis client error:", error);
    });
}

export function isRedisConnected() {
    return pubClient.isReady && subClient.isReady;
}

export async function connectRedis() {
    await Promise.all([pubClient.connect(), subClient.connect()]);
}
