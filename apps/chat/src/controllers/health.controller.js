import { isMongoConnected } from "../config/database.js";

export function getHealthHandler(_request, response) {
    const healthy = isMongoConnected();
    response.status(healthy ? 200 : 503).json({
        status: healthy ? "ok" : "unavailable"
    });
}
