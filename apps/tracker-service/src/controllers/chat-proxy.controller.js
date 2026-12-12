const CHAT_SERVICE_URL = process.env.CHAT_SERVICE_URL ?? "http://localhost:3100";

export function createChatProxyHandler(fetchChat = fetch) {
    return async (request, response) => {
        try {
            const method = request.method;
            const headers = {
                authorization: request.get("authorization")
            };
            const options = { method, headers };
            if (method !== "GET") {
                headers["content-type"] = "application/json";
                options.body = JSON.stringify(request.body ?? {});
            }

            const chatResponse = await fetchChat(
                `${CHAT_SERVICE_URL.replace(/\/+$/, "")}${request.originalUrl}`,
                options
            );
            const body = await chatResponse.json();
            response.status(chatResponse.status).json(body);
        } catch (error) {
            console.error("Chat service request failed:", error);
            response.status(502).json({ error: "Chat service is unavailable." });
        }
    };
}

export const createChatProxy = createChatProxyHandler();
