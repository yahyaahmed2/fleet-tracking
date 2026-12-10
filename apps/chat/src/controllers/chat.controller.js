import { createDirectChat } from "../services/chat.service.js";
   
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
