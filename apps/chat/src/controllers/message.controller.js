import { createMessage } from "../services/message.service.js";
import { emitChatMessage } from "../sockets/socketServer.js";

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
