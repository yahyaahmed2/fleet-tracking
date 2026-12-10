import { Router } from "express";
import { createChatHandler } from "../controllers/chat.controller.js";

export const chatsRouter = Router();

chatsRouter.post("/chats", createChatHandler);
