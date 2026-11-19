import { Router } from "express";
import { createHistoryHandler, createHistoryDaysHandler } from "../controllers/history.controller.js";
import { requireOwnedDevice } from "../middleware/authentication.js";

export const historyRouter = Router();

historyRouter.get("/devices/:id/history", requireOwnedDevice, createHistoryHandler());
historyRouter.get("/devices/:id/history/days", requireOwnedDevice, createHistoryDaysHandler());