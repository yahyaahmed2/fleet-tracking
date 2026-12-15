import { Router } from "express";
import {
    createAndSimulateDevice,
    createDeviceHandler,
    deleteDeviceHandler,
    getDeviceHandler,
    getDevicesHandler,
    updateDeviceHandler
} from "../controllers/devices.controller.js";

export const devicesRouter = Router();
devicesRouter.get("/devices", getDevicesHandler);
devicesRouter.post("/devices", createDeviceHandler);
devicesRouter.post("/devices/simulate", createAndSimulateDevice);
devicesRouter.get("/devices/:deviceId", getDeviceHandler);
devicesRouter.put("/devices/:deviceId", updateDeviceHandler);
devicesRouter.patch("/devices/:deviceId", updateDeviceHandler);
devicesRouter.delete("/devices/:deviceId", deleteDeviceHandler);
