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

export async function searchChatParticipants(query, userId) {
    const search = typeof query === "string" ? query.trim() : "";
    if (search.length < 2 || search.length > 80) {
        throw createChatError("Search must be between 2 and 80 characters.", 400);
    }

    const escapedSearch = search.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
    const users = await mongoose.connection.collection("users").find(
        {
            _id: { $ne: new mongoose.Types.ObjectId(userId) },
            email: { $regex: `^${escapedSearch.toLowerCase()}` }
        },
        { projection: { _id: 1, email: 1 } }
    ).sort({ email: 1 }).limit(20).toArray();

    return users.map((user) => ({
        id: user._id.toString(),
        email: user.email
    }));
}
