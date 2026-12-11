import { Router } from "express";
import {
    getMessageHistoryHandler,
    sendMessageHandler
} from "../controllers/message.controller.js";

export const messagesRouter = Router();

messagesRouter.get("/chats/:chatId/messages", getMessageHistoryHandler);
messagesRouter.post("/chats/:chatId/messages", sendMessageHandler);
