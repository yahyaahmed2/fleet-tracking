import { Router } from "express";
import { createChatProxy } from "../controllers/chat-proxy.controller.js";

export const chatRouter = Router();

chatRouter.post("/chats", createChatProxy);
