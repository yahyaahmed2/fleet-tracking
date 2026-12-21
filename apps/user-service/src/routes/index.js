import { Router } from "express";
import { authenticate } from "../middleware/authentication.js";
import { adminRouter } from "./admin.routes.js";
import { authRouter } from "./auth.routes.js";
import { roleRouter } from "./role.routes.js";
import { geofenceRouter } from "./geofence.routes.js";

export const apiRouter = Router();
apiRouter.use(authRouter);
apiRouter.use(authenticate, adminRouter, roleRouter, geofenceRouter);
