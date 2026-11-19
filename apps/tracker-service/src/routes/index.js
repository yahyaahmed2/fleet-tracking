import { Router } from "express";
import { authRouter } from "./auth.routes.js";
import { devicesRouter } from "./devices.routes.js";
import { historyRouter } from "./history.routes.js";
import { geofenceRouter } from "./geofence.routes.js";
import { authenticate } from "../middleware/authentication.js";
export const apiRouter = Router();
apiRouter.use(authRouter);
apiRouter.use(authenticate, devicesRouter, historyRouter, geofenceRouter);
