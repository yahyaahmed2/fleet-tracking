import assert from "node:assert/strict";
import test from "node:test";
import type { Request, Response } from "express";
import { buildTelemetryHistoryFilter } from "../mongodb/index.js";
import { createHistoryHandler, parseHistoryParams } from "./history.js";

function makeResponse() {
  let statusCode = 200;
  let body: unknown;
  const response = {
    status(code: number) {
      statusCode = code;
      return this as unknown as Response;
    },
    json(value: unknown) {
      body = value;
      return this as unknown as Response;
    }
  } as unknown as Response;

  return { response, get statusCode() { return statusCode; }, get body() { return body; } };
}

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
  assert.equal(parseHistoryParams({ from: "2026-11-08T00:00:00Z", to: "2026-11-08T01:00:00Z", page: "1", limit: "1" })?.limit, 1);
  assert.equal(parseHistoryParams({ from: "2026-11-08T00:00:00Z", to: "2026-11-08T01:00:00Z", limit: "1000" })?.limit, 1000);
  assert.equal(parseHistoryParams({ from: "2026-11-08T00:00:00Z", to: "2026-11-08T01:00:00Z", page: "1.5" }), undefined);
});

test("accepts a zero-duration range at the same timestamp", () => {
  const params = parseHistoryParams({
    from: "2026-11-08T00:00:00Z",
    to: "2026-11-08T00:00:00Z"
  });

  assert.equal(params?.from.toISOString(), "2026-11-08T00:00:00.000Z");
  assert.equal(params?.to.toISOString(), "2026-11-08T00:00:00.000Z");
});

test("returns history results and applies the requested pagination offset", async () => {
  const points = [{ recordedAt: "2026-11-08T00:30:00.000Z", lat: 30, lng: 31 }];
  const calls: unknown[][] = [];
  const handler = createHistoryHandler(async (...args) => {
    calls.push(args);
    return points as unknown as Awaited<ReturnType<typeof import("../mongodb/index.js").getTelemetryHistory>>;
  });
  const result = makeResponse();
  const request = {
    params: { id: "TRK-0001" },
    query: {
      from: "2026-11-08T00:00:00Z",
      to: "2026-11-08T01:00:00Z",
      page: "3",
      limit: "10"
    }
  } as unknown as Request;

  await handler(request, result.response, () => undefined);

  assert.equal(result.statusCode, 200);
  assert.deepEqual(result.body, { data: points, pagination: { page: 3, limit: 10 } });
  assert.deepEqual(calls, [[
    "TRK-0001",
    new Date("2026-11-08T00:00:00.000Z"),
    new Date("2026-11-08T01:00:00.000Z"),
    20,
    10
  ]]);
});

test("rejects invalid endpoint ranges before querying history", async () => {
  let queried = false;
  const handler = createHistoryHandler(async () => {
    queried = true;
    return [] as unknown as Awaited<ReturnType<typeof import("../mongodb/index.js").getTelemetryHistory>>;
  });
  const result = makeResponse();
  const request = {
    params: { id: "TRK-0001" },
    query: { from: "2026-11-08T00:00:00Z", to: "2026-11-09T00:00:00.001Z" }
  } as unknown as Request;

  await handler(request, result.response, () => undefined);

  assert.equal(result.statusCode, 400);
  assert.equal(queried, false);
});

test("builds an inclusive device and recorded-time filter", () => {
  assert.deepEqual(
    buildTelemetryHistoryFilter("TRK-0001", new Date("2026-11-08T00:00:00Z"), new Date("2026-11-08T01:00:00Z")),
    {
      deviceId: "TRK-0001",
      recordedAt: {
        $gte: new Date("2026-11-08T00:00:00.000Z"),
        $lte: new Date("2026-11-08T01:00:00.000Z")
      }
    }
  );
});