import { Router } from "express";
import { getDevicesHandler, createAndSimulateDevice } from "../controllers/devices.controller.js";

export const devicesRouter = Router();
devicesRouter.get("/devices", getDevicesHandler);
devicesRouter.post("/devices/simulate", createAndSimulateDevice);
