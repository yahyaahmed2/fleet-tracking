import {
    DEFAULT_LIMIT,
    DEFAULT_PAGE,
    HISTORY_RETENTION_MS,
    MAX_LIMIT,
    MAX_RANGE_MS
} from "./historyParams.constants.js";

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

export function parseHistoryParams(query, now = new Date()) {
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
        from.getTime() < now.getTime() - HISTORY_RETENTION_MS ||
        page === undefined ||
        page < 1 ||
        limit === undefined ||
        limit < 1 ||
        limit > MAX_LIMIT) {
        return undefined;
    }
    return { from, to, page, limit };
}