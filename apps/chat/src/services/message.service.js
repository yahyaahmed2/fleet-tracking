import mongoose from "mongoose";
import { ChatModel } from "../models/chat.model.js";
import { MessageModel } from "../models/message.model.js";

function createMessageError(message, status) {
    const error = new Error(message);
    error.status = status;
    return error;
}

export async function createMessage(chatId, userId, content) {
    const text = typeof content === "string" ? content.trim() : "";
    if (
        typeof chatId !== "string" ||
        !mongoose.isValidObjectId(chatId) ||
        !text ||
        text.length > 2000
    ) {
        throw createMessageError("Invalid message.", 400);
    }

    const chat = await ChatModel.findOne({ _id: chatId, users: userId });
    if (!chat) {
        throw createMessageError("Chat not found.", 404);
    }

    const message = await MessageModel.create({
        chat: chat._id,
        sender: userId,
        content: text,
        readBy: [userId]
    });
    chat.latestMessage = message._id;
    await chat.save();

    return { chatId: chat._id.toString(), message: message.toObject() };
}
