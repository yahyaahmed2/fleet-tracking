import { Router } from "express";
import { devicesRouter } from "./devices.js";
import { historyRouter } from "./history.js";

export const apiRouter = Router();

apiRouter.use(devicesRouter, historyRouter);