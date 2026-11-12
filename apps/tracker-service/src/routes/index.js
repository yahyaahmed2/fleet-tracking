import { Router } from "express";
import { devicesRouter } from "./devices/devices.js";
import { historyRouter } from "./history/history.js";
export const apiRouter = Router();
apiRouter.use(devicesRouter, historyRouter);
