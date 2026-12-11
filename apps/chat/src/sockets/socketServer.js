import { createAdapter } from "@socket.io/redis-adapter";
import mongoose from "mongoose";
import { Server } from "socket.io";
import { pubClient, subClient } from "../config/redis.js";
import { ChatModel } from "../models/chat.model.js";
import { createMessage } from "../services/message.service.js";
import { verifyAccessToken } from "../../../tracker-service/src/services/auth-token.service.js";

let socketServer;

export function initializeSocketServer(httpServer) {
    socketServer = new Server(httpServer, {
        cors: { origin: process.env.SOCKET_CORS_ORIGIN ?? "*" }
    });
    socketServer.adapter(createAdapter(pubClient, subClient));

    socketServer.use((socket, next) => {
        try {
            const user = verifyAccessToken(socket.handshake.auth?.token);
            if (!user) {
                next(new Error("Authentication is required."));
                return;
            }
            socket.data.userId = user.id;
            next();
        } catch (error) {
            next(error);
        }
    });

    socketServer.on("connection", (socket) => {
        socket.on("chat:join", async (chatId) => {
            if (typeof chatId !== "string" || !mongoose.isValidObjectId(chatId)) {
                socket.emit("chat:error", "Invalid chat.");
                return;
            }
            try {
                const chat = await ChatModel.exists({
                    _id: chatId,
                    users: socket.data.userId
                });
                if (!chat) {
                    socket.emit("chat:error", "Chat not found.");
                    return;
                }
                await socket.join(`chat:${chatId}`);
            } catch (error) {
                console.error("Could not join chat:", error);
                socket.emit("chat:error", "Could not join chat.");
            }
        });

        socket.on("chat:send", async (payload = {}) => {
            const { chatId, content } = payload ?? {};
            try {
                const result = await createMessage(chatId, socket.data.userId, content);
                emitChatMessage(result.chatId, result.message);
            } catch (error) {
                if (error.status) {
                    socket.emit("chat:error", error.message);
                    return;
                }
                console.error("Could not send chat message:", error);
                socket.emit("chat:error", "Could not send message.");
            }
        });
    });

    return socketServer;
}

export function emitChatMessage(chatId, message) {
    socketServer.to(`chat:${chatId}`).emit("chat:message", message);
}
