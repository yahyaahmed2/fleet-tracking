const CHAT_SERVICE_URL = process.env.CHAT_SERVICE_URL ?? "http://localhost:3100";

export function createChatProxyHandler(fetchChat = fetch) {
    return async (request, response) => {
        try {
            const chatResponse = await fetchChat(`${CHAT_SERVICE_URL}/api/chats`, {
                method: "POST",
                headers: {
                    authorization: request.get("authorization"),
                    "content-type": "application/json"
                },
                body: JSON.stringify(request.body ?? {})
            });
            const body = await chatResponse.json();
            response.status(chatResponse.status).json(body);
        } catch (error) {
            console.error("Chat service request failed:", error);
            response.status(502).json({ error: "Chat service is unavailable." });
        }
    };
}

export const createChatProxy = createChatProxyHandler();
