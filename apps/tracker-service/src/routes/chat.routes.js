import { Router } from "express";
import { createChatProxy } from "../controllers/chat-proxy.controller.js";

export const chatRouter = Router();

chatRouter.get("/chat/participants", createChatProxy);
chatRouter.post("/chats", createChatProxy);
chatRouter.get("/chats/:chatId/messages", createChatProxy);
chatRouter.post("/chats/:chatId/messages", createChatProxy);
