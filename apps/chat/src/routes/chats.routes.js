import { Router } from "express";
import {
    createChatHandler,
    searchChatParticipantsHandler
} from "../controllers/chat.controller.js";

export const chatsRouter = Router();

chatsRouter.get("/chat/participants", searchChatParticipantsHandler);
chatsRouter.post("/chats", createChatHandler);
