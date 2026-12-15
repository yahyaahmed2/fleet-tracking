import { Router } from "express";
import { getSimulatorDevicesHandler } from "../controllers/devices.controller.js";
import { authenticateSimulator } from "../middleware/simulator-authentication.js";

export const internalRouter = Router();

internalRouter.get("/simulator/devices", authenticateSimulator, getSimulatorDevicesHandler);
