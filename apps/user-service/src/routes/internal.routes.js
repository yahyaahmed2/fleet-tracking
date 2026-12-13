import { Router } from "express";
import { getAccessContextHandler } from "../controllers/internal.controller.js";
import { authenticate } from "../middleware/authentication.js";

export const internalRouter = Router();
internalRouter.post("/access", authenticate, getAccessContextHandler);
