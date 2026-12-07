import { Router } from "express";
import {
    assignDeviceToUserHandler,
    unassignDeviceFromUserHandler,
    getUsersHandler
} from "../controllers/admin.controller.js";
import { requireAdmin } from "../middleware/authentication.js";

export const adminRouter = Router();
adminRouter.get("/admin/users", requireAdmin, getUsersHandler);
adminRouter.put(
    "/admin/users/:userId/devices/:deviceId",
    requireAdmin,
    assignDeviceToUserHandler
);
adminRouter.delete(
    "/admin/users/:userId/devices/:deviceId",
    requireAdmin,
    unassignDeviceFromUserHandler
);
