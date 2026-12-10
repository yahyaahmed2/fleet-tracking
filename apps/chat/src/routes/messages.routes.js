import { Router } from "express";
import { sendMessageHandler } from "../controllers/message.controller.js";

export const messagesRouter = Router();

messagesRouter.post("/chats/:chatId/messages", sendMessageHandler);
