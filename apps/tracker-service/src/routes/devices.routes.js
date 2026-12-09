import { Router } from "express";
import { getDevicesHandler, createAndSimulateDevice } from "../controllers/devices.controller.js";
import { setDeviceAccessFilter } from "../middleware/authentication.js";

export const devicesRouter = Router();
devicesRouter.get("/devices", setDeviceAccessFilter, getDevicesHandler);
devicesRouter.post("/devices/simulate", createAndSimulateDevice);
