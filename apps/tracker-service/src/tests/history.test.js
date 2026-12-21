import assert from "node:assert/strict";
import test from "node:test";
import { buildTelemetryHistoryDaysPipeline, buildTelemetryHistoryFilter } from "../services/telemetry.service.js";
import { createHistoryDaysHandler, createHistoryHandler } from "../controllers/history.controller.js";
import { parseHistoryParams } from "../utils/historyParams.js";
import {
    HISTORY_RETENTION_MS,
    HISTORY_RETENTION_SECONDS
} from "../utils/historyParams.constants.js";
import { TelemetryModel } from "../models/telemetry.model.js";
import { makeResponse } from "./test-utils.js";
const NOW = new Date("2026-12-14T00:00:00.000Z");

test("accepts history ranges within 90 days and applies pagination defaults", () => {
    const params = parseHistoryParams({
        from: "2026-11-08T00:00:00.000Z",
        to: "2026-11-09T00:00:00.000Z"
    }, NOW);
    assert.deepEqual(params, {
        from: new Date("2026-11-08T00:00:00.000Z"),
        to: new Date("2026-11-09T00:00:00.000Z"),
        page: 1,
        limit: 100
    });
});
test("rejects invalid, reversed, over-90-day, and expired ranges", () => {
    assert.equal(parseHistoryParams({ from: "invalid", to: "2026-11-09T00:00:00Z" }, NOW), undefined);
    assert.equal(parseHistoryParams({ from: "2026-11-09T00:00:00Z", to: "2026-11-08T00:00:00Z" }, NOW), undefined);
    assert.equal(parseHistoryParams({
        from: "2026-09-14T00:00:00.000Z",
        to: "2026-12-14T00:00:00.001Z"
    }, NOW), undefined);
    assert.equal(parseHistoryParams({
        from: new Date(NOW.getTime() - HISTORY_RETENTION_MS - 1).toISOString(),
        to: new Date(NOW.getTime() - HISTORY_RETENTION_MS).toISOString()
    }, NOW), undefined);
});
test("accepts the exact 90-day retention boundary", () => {
    const from = new Date(NOW.getTime() - HISTORY_RETENTION_MS);
    assert.ok(parseHistoryParams({
        from: from.toISOString(),
        to: NOW.toISOString()
    }, NOW));
});
test("validates pagination and enforces the maximum limit", () => {
    const params = parseHistoryParams({
        from: "2026-11-08T00:00:00Z",
        to: "2026-11-08T01:00:00Z",
        page: "3",
        limit: "25"
    }, NOW);
    assert.equal(params?.page, 3);
    assert.equal(params?.limit, 25);
    assert.equal(parseHistoryParams({ from: "2026-11-08T00:00:00Z", to: "2026-11-08T01:00:00Z", page: "0" }, NOW), undefined);
    assert.equal(parseHistoryParams({ from: "2026-11-08T00:00:00Z", to: "2026-11-08T01:00:00Z", limit: "1001" }, NOW), undefined);
    assert.equal(parseHistoryParams({ from: "2026-11-08T00:00:00Z", to: "2026-11-08T01:00:00Z", page: "1", limit: "1" }, NOW)?.limit, 1);
    assert.equal(parseHistoryParams({ from: "2026-11-08T00:00:00Z", to: "2026-11-08T01:00:00Z", limit: "1000" }, NOW)?.limit, 1000);
    assert.equal(parseHistoryParams({ from: "2026-11-08T00:00:00Z", to: "2026-11-08T01:00:00Z", page: "1.5" }, NOW), undefined);
});
test("accepts a zero-duration range at the same timestamp", () => {
    const params = parseHistoryParams({
        from: "2026-11-08T00:00:00Z",
        to: "2026-11-08T00:00:00Z"
    }, NOW);
    assert.equal(params?.from.toISOString(), "2026-11-08T00:00:00.000Z");
    assert.equal(params?.to.toISOString(), "2026-11-08T00:00:00.000Z");
});
test("returns history results and applies the requested pagination offset", async () => {
    const from = new Date(Date.now() - 60_000);
    const to = new Date(Date.now() - 30_000);
    const points = [{ recordedAt: "2026-11-08T00:30:00.000Z", lat: 30, lng: 31 }];
    const calls = [];
    const handler = createHistoryHandler(async (...args) => {
        calls.push(args);
        return points;
    });
    const result = makeResponse();
    const request = {
        params: { id: "TRK-0001" },
        query: {
            from: from.toISOString(),
            to: to.toISOString(),
            page: "3",
            limit: "10"
        }
    };
    await handler(request, result.response, () => undefined);
    assert.equal(result.statusCode, 200);
    assert.deepEqual(result.body, { data: points, pagination: { page: 3, limit: 10 } });
    assert.deepEqual(calls, [[
        "TRK-0001",
        from,
        to,
        20,
        10
    ]]);
});
test("rejects invalid endpoint ranges before querying history", async () => {
    const from = Date.now() - HISTORY_RETENTION_MS + 1_000;
    let queried = false;
    const handler = createHistoryHandler(async () => {
        queried = true;
        return [];
    });
    const result = makeResponse();
    const request = {
        params: { id: "TRK-0001" },
        query: {
            from: new Date(from).toISOString(),
            to: new Date(from + HISTORY_RETENTION_MS + 1).toISOString()
        }
    };
    await handler(request, result.response, () => undefined);
    assert.equal(result.statusCode, 400);
    assert.equal(queried, false);
});
test("builds an inclusive device and recorded-time filter", () => {
    assert.deepEqual(buildTelemetryHistoryFilter("TRK-0001", new Date("2026-11-08T00:00:00Z"), new Date("2026-11-08T01:00:00Z")), {
        deviceId: "TRK-0001",
        recordedAt: {
            $gte: new Date("2026-11-08T00:00:00.000Z"),
            $lte: new Date("2026-11-08T01:00:00.000Z")
        }
    });
});
test("groups available history dates by UTC day in descending order", () => {
    assert.deepEqual(buildTelemetryHistoryDaysPipeline("TRK-0001", NOW), [
        { $match: { deviceId: "TRK-0001" } },
        {
            $addFields: {
                normalizedRecordedAt: {
                    $convert: {
                        input: "$recordedAt",
                        to: "date",
                        onError: null,
                        onNull: null
                    }
                }
            }
        },
        {
            $match: {
                normalizedRecordedAt: {
                    $gte: new Date(NOW.getTime() - HISTORY_RETENTION_MS)
                }
            }
        },
        {
            $group: {
                _id: {
                    $dateToString: {
                        date: "$normalizedRecordedAt",
                        format: "%Y-%m-%d",
                        timezone: "UTC"
                    }
                }
            }
        },
        { $sort: { _id: -1 } }
    ]);
});
test("expires telemetry after the 90-day retention period", () => {
    assert.ok(TelemetryModel.schema.indexes().some(([keys, options]) =>
        keys.recordedAt === 1 && options.expireAfterSeconds === HISTORY_RETENTION_SECONDS
    ));
});
test("returns only available history days for the requested device", async () => {
    const availableDays = ["2026-11-10", "2026-11-08"];
    const calls = [];
    const handler = createHistoryDaysHandler(async (deviceId) => {
        calls.push(deviceId);
        return availableDays;
    });
    const result = makeResponse();
    await handler({ params: { id: "TRK-0001" } }, result.response, () => undefined);
    assert.equal(result.statusCode, 200);
    assert.deepEqual(result.body, { data: availableDays });
    assert.deepEqual(calls, ["TRK-0001"]);
});
