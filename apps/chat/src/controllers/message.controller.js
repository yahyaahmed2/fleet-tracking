import { createMessage, getChatMessages } from "../services/message.service.js";
import { emitChatMessage } from "../sockets/socketServer.js";

function parsePagination(query) {
    const parseValue = (value, fallback) => {
        if (value === undefined) {
            return fallback;
        }
        if (typeof value !== "string" || !/^[1-9]\d*$/.test(value)) {
            return undefined;
        }
        const parsed = Number(value);
        return Number.isSafeInteger(parsed) ? parsed : undefined;
    };

    const page = parseValue(query.page, 1);
    const limit = parseValue(query.limit, 50);
    if (page === undefined || limit === undefined || limit > 100) {
        return undefined;
    }

    const skip = (page - 1) * limit;
    return Number.isSafeInteger(skip) ? { page, limit, skip } : undefined;
}

export async function sendMessageHandler(request, response) {
    try {
        const result = await createMessage(
            request.params.chatId,
            request.user.id,
            request.body?.content
        );
        emitChatMessage(result.chatId, result.message);
        response.status(201).json({ data: result.message });
    } catch (error) {
        if (error.status) {
            response.status(error.status).json({ error: error.message });
            return;
        }
        console.error("Failed to send chat message:", error);
        response.status(500).json({ error: "Failed to send chat message." });
    }
}

export async function getMessageHistoryHandler(request, response) {
    const pagination = parsePagination(request.query);
    if (!pagination) {
        response.status(400).json({ error: "Invalid pagination." });
        return;
    }

    try {
        const result = await getChatMessages(
            request.params.chatId,
            request.user.id,
            pagination.skip,
            pagination.limit
        );
        response.status(200).json({
            data: result.messages,
            pagination: {
                page: pagination.page,
                limit: pagination.limit,
                hasMore: result.hasMore
            }
        });
    } catch (error) {
        if (error.status) {
            response.status(error.status).json({ error: error.message });
            return;
        }
        console.error("Failed to load chat history:", error);
        response.status(500).json({ error: "Failed to load chat history." });
    }
}
