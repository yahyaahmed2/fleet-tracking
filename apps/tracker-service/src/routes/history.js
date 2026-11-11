import { Router } from "express";
import { getTelemetryHistory, getTelemetryHistoryDays } from "../mongodb/index.js";
const MAX_RANGE_MS = 24 * 60 * 60 * 1000;
const DEFAULT_PAGE = 1;
const DEFAULT_LIMIT = 100;
const MAX_LIMIT = 1000;
function parseInteger(value, fallback) {
    if (value === undefined) {
        return fallback;
    }
    if (typeof value !== "string" || !/^\d+$/.test(value)) {
        return undefined;
    }
    const parsed = Number(value);
    return Number.isSafeInteger(parsed) ? parsed : undefined;
}
export function parseHistoryParams(query) {
    if (typeof query.from !== "string" || typeof query.to !== "string") {
        return undefined;
    }
    const from = new Date(query.from);
    const to = new Date(query.to);
    const page = parseInteger(query.page, DEFAULT_PAGE);
    const limit = parseInteger(query.limit, DEFAULT_LIMIT);
    if (Number.isNaN(from.getTime()) ||
        Number.isNaN(to.getTime()) ||
        to < from ||
        to.getTime() - from.getTime() > MAX_RANGE_MS ||
        page === undefined ||
        page < 1 ||
        limit === undefined ||
        limit < 1 ||
        limit > MAX_LIMIT) {
        return undefined;
    }
    return { from, to, page, limit };
}
export const historyRouter = Router();
export function createHistoryHandler(fetchHistory = getTelemetryHistory) {
    return async (request, response) => {
        const deviceId = request.params.id;
        if (typeof deviceId !== "string") {
            response.status(400).json({ error: "Invalid device ID." });
            return;
        }
        const params = parseHistoryParams(request.query);
        if (!params) {
            response.status(400).json({ error: "Provide a valid from/to range of at most 24 hours and valid pagination." });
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
historyRouter.get("/devices/:id/history", createHistoryHandler());
historyRouter.get("/devices/:id/history/days", createHistoryDaysHandler());
