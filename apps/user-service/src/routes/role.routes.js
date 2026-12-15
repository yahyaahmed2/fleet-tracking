import {Router} from "express";
import {
    createNewRole,
    getAllRoles,
    deleteRole,
    assignDeviceToRole,
    assignUserToRole,
    deleteVehicleFromRole
} from "../controllers/role.controller.js";
import { requireAdmin } from "../middleware/authentication.js";

export const roleRouter = Router();

roleRouter.get("/roles", requireAdmin, getAllRoles);
roleRouter.post("/roles", requireAdmin, createNewRole);
roleRouter.post("/roles/assign", requireAdmin, assignDeviceToRole);
roleRouter.post("/roles/assign-users", requireAdmin, assignUserToRole);
roleRouter.delete("/roles/:id", requireAdmin, deleteRole)
roleRouter.delete("/roles/devices/:id", requireAdmin, deleteVehicleFromRole)
