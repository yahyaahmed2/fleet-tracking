import { Router } from "express";
import { createHistoryHandler, createHistoryDaysHandler } from "./history.handler.js";

export const historyRouter = Router();

historyRouter.get("/devices/:id/history", createHistoryHandler());
historyRouter.get("/devices/:id/history/days", createHistoryDaysHandler());