import { getTelemetryHistory, getTelemetryHistoryDays } from "../services/telemetry.service.js";
import { parseHistoryParams } from "../utils/historyParams.js";

export function createHistoryHandler(fetchHistory = getTelemetryHistory) {
    return async (request, response) => {
        const deviceId = request.params.id;
        if (typeof deviceId !== "string") {
            response.status(400).json({ error: "Invalid device ID." });
            return;
        }
        const params = parseHistoryParams(request.query);
        if (!params) {
            response.status(400).json({ error: "Provide a valid from/to range within the last 90 days and valid pagination." });
            return;
        }
        try {
            const points = await fetchHistory(deviceId, params.from, params.to, (params.page - 1) * params.limit, params.limit);
            response.json({
                data: points,
                pagination: { page: params.page, limit: params.limit }
            });
        }
        catch (error) {
            console.error("Failed to fetch telemetry history:", error);
            response.status(500).json({ error: "Failed to fetch telemetry history." });
        }
    };
}

export function createHistoryDaysHandler(fetchDays = getTelemetryHistoryDays) {
    return async (request, response) => {
        const deviceId = request.params.id;
        if (typeof deviceId !== "string") {
            response.status(400).json({ error: "Invalid device ID." });
            return;
        }
        try {
            const days = await fetchDays(deviceId);
            response.json({ data: days });
        }
        catch (error) {
            console.error("Failed to fetch telemetry history days:", error);
            response.status(500).json({ error: "Failed to fetch telemetry history days." });
        }
    };
}