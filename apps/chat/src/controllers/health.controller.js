import { isMongoConnected } from "../config/database.js";
import { isRedisConnected } from "../config/redis.js";

export function getHealthHandler(_request, response) {
    const healthy = isMongoConnected() && isRedisConnected();
    response.status(healthy ? 200 : 503).json({
        status: healthy ? "ok" : "unavailable"
    });
}
