import assert from "node:assert/strict";
import test from "node:test";
import { buildTelemetryHistoryFilter } from "../mongodb/index.js";
import { parseHistoryParams } from "./history.js";

test("accepts a range up to 24 hours and applies pagination defaults", () => {
  const params = parseHistoryParams({
    from: "2026-11-08T00:00:00.000Z",
    to: "2026-11-09T00:00:00.000Z"
  });

  assert.deepEqual(params, {
    from: new Date("2026-11-08T00:00:00.000Z"),
    to: new Date("2026-11-09T00:00:00.000Z"),
    page: 1,
    limit: 100
  });
});

test("rejects invalid, reversed, and over-24-hour ranges", () => {
  assert.equal(parseHistoryParams({ from: "invalid", to: "2026-11-09T00:00:00Z" }), undefined);
  assert.equal(parseHistoryParams({ from: "2026-11-09T00:00:00Z", to: "2026-11-08T00:00:00Z" }), undefined);
  assert.equal(parseHistoryParams({ from: "2026-11-07T23:59:59.999Z", to: "2026-11-09T00:00:00Z" }), undefined);
});

test("validates pagination and enforces the maximum limit", () => {
  const params = parseHistoryParams({
    from: "2026-11-08T00:00:00Z",
    to: "2026-11-08T01:00:00Z",
    page: "3",
    limit: "25"
  });

  assert.equal(params?.page, 3);
  assert.equal(params?.limit, 25);
  assert.equal(parseHistoryParams({ from: "2026-11-08T00:00:00Z", to: "2026-11-08T01:00:00Z", page: "0" }), undefined);
  assert.equal(parseHistoryParams({ from: "2026-11-08T00:00:00Z", to: "2026-11-08T01:00:00Z", limit: "1001" }), undefined);
});

test("builds an inclusive device and recorded-time filter", () => {
  assert.deepEqual(
    buildTelemetryHistoryFilter("TRK-0001", new Date("2026-11-08T00:00:00Z"), new Date("2026-11-08T01:00:00Z")),
    {
      deviceId: "TRK-0001",
      recordedAt: {
        $gte: "2026-11-08T00:00:00.000Z",
        $lte: "2026-11-08T01:00:00.000Z"
      }
    }
  );
});