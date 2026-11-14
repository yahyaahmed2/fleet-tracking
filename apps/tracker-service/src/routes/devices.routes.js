import { Router } from "express";
import { getDevicesHandler } from "../controllers/devices.controller.js";

export const devicesRouter = Router();
devicesRouter.get("/devices", getDevicesHandler);
