import { Router } from "express";
import { authenticate } from "../middleware/authentication.js";
import { messagesRouter } from "./messages.routes.js";

export const apiRouter = Router();

apiRouter.use(authenticate, messagesRouter);
