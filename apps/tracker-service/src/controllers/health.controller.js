import { isMongoConnected } from "../config/database.js";
import { isRabbitConnected } from "../messaging/rabbitmq/index.js";

export function getHealth(_request, response) {
    const mongoConnected = isMongoConnected();
    const rabbitConnected = isRabbitConnected();
    const healthy = mongoConnected && rabbitConnected;
    response.status(healthy ? 200 : 503).json({
        status: healthy ? "ok" : "unhealthy",
        mongodb: mongoConnected ? "connected" : "disconnected",
        rabbitmq: rabbitConnected ? "connected" : "disconnected"
    });
}
