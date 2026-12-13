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

export const geofenceRouter = Router();

geofenceRouter.get("/geofence-events", listGeofenceEventsHandler);
geofenceRouter.post("/geofences", createGeofenceHandler);
geofenceRouter.get("/geofences", listGeofencesHandler);
geofenceRouter.get("/geofences/:id", getGeofenceHandler);
geofenceRouter.patch("/geofences/:id", updateGeofenceHandler);
geofenceRouter.delete("/geofences/:id", deleteGeofenceHandler);
geofenceRouter.put("/geofences/:id/devices", replaceGeofenceDevicesHandler);
