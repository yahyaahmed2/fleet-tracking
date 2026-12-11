import mongoose from "mongoose";
import { ChatModel } from "../models/chat.model.js";

function createChatError(message, status) {
    const error = new Error(message);
    error.status = status;
    return error;
}

export async function createDirectChat(userId, participantId) {
    if (
        typeof participantId !== "string" ||
        !mongoose.isObjectIdOrHexString(participantId)
    ) {
        throw createChatError("A valid participant ID is required.", 400);
    }

    const currentUserId = new mongoose.Types.ObjectId(userId);
    const otherUserId = new mongoose.Types.ObjectId(participantId);
    if (currentUserId.equals(otherUserId)) {
        throw createChatError("You cannot create a chat with yourself.", 400);
    }

    const participant = await mongoose.connection.collection("users").findOne(
        { _id: otherUserId },
        { projection: { _id: 1 } }
    );
    if (!participant) {
        throw createChatError("Participant not found.", 404);
    }

    const existingChat = await ChatModel.findOne({
        users: { $all: [currentUserId, otherUserId], $size: 2 }
    });
    if (existingChat) {
        return { chat: existingChat, created: false };
    }

    const chat = await ChatModel.create({ users: [currentUserId, otherUserId] });
    return { chat, created: true };
}
