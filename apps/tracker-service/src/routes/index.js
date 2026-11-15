import { Router } from "express";
import { devicesRouter } from "./devices.routes.js";
import { historyRouter } from "./history.routes.js";
import { geofenceRouter } from "./geofence.routes.js";
export const apiRouter = Router();
apiRouter.use(devicesRouter, historyRouter, geofenceRouter);
