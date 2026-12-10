import { Router } from "express";
import { authenticate } from "../middleware/authentication.js";
import { chatsRouter } from "./chats.routes.js";
import { messagesRouter } from "./messages.routes.js";

export const apiRouter = Router();

apiRouter.use(authenticate, chatsRouter, messagesRouter);
