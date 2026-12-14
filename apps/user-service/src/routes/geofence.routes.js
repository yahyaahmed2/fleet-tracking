import { Router } from "express";
import {
    createGeofenceHandler,
    deleteGeofenceHandler,
    getGeofenceHandler,
    listGeofenceEventsHandler,
    listGeofencesHandler,
    replaceGeofenceDevicesHandler,
    updateGeofenceHandler
} from "../controllers/geofence.controller.js";
import { requireAdmin } from "../middleware/authentication.js";

export const geofenceRouter = Router();

geofenceRouter.get("/geofence-events", listGeofenceEventsHandler);
geofenceRouter.post("/geofences", requireAdmin, createGeofenceHandler);
geofenceRouter.get("/geofences", listGeofencesHandler);
geofenceRouter.get("/geofences/:id", getGeofenceHandler);
geofenceRouter.patch("/geofences/:id", requireAdmin, updateGeofenceHandler);
geofenceRouter.delete("/geofences/:id", requireAdmin, deleteGeofenceHandler);
geofenceRouter.put("/geofences/:id/devices", requireAdmin, replaceGeofenceDevicesHandler);
