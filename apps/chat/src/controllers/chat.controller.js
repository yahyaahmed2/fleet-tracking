import {
    createDirectChat,
    searchChatParticipants
} from "../services/chat.service.js";

export async function createChatHandler(request, response) {
    try {
        const result = await createDirectChat(
            request.user.id,
            request.body?.participantId
        );
        response.status(result.created ? 201 : 200).json({ data: result.chat });
    } catch (error) {
        if (error.status) {
            response.status(error.status).json({ error: error.message });
            return;
        }
        console.error("Failed to create chat:", error);
        response.status(500).json({ error: "Failed to create chat." });
    }
}

export async function searchChatParticipantsHandler(request, response) {
    try {
        const participants = await searchChatParticipants(
            request.query.query,
            request.user.id
        );
        response.status(200).json({ data: participants });
    } catch (error) {
        if (error.status) {
            response.status(error.status).json({ error: error.message });
            return;
        }
        console.error("Failed to search chat participants:", error);
        response.status(500).json({ error: "Failed to search participants." });
    }
}
