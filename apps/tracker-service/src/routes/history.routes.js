import { Router } from "express";
import { createHistoryHandler, createHistoryDaysHandler } from "../controllers/history.controller.js";

export const historyRouter = Router();

historyRouter.get("/devices/:id/history", createHistoryHandler());
historyRouter.get("/devices/:id/history/days", createHistoryDaysHandler());