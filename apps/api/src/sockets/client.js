import { getAccessContext } from "../http-proxy.js";

async function requestChat(chatBaseUrl, token, path, options = {}) {
    const response = await fetch(new URL(path, chatBaseUrl), {
        ...options,
        headers: {
            authorization: `Bearer ${token}`,
            ...(options.body && { "content-type": "application/json" })
        },
        signal: AbortSignal.timeout(10_000)
    });
    const payload = await response.json().catch(() => ({}));
    return { response, payload };
}

export function configureClientSockets(io, userBaseUrl, chatBaseUrl) {
    io.use(async (socket, next) => {
        try {
            const access = await getAccessContext(
                userBaseUrl,
                `Bearer ${socket.handshake.auth?.token ?? ""}`
            );
            if (access.status !== 200 || !access.userId) {
                next(new Error(access.body?.error ?? "Authentication is required."));
                return;
            }
            socket.data.userRole = access.role;
            socket.data.deviceIds = access.deviceIds;
            next();
        } catch (error) {
            console.error("Socket authentication failed:", error);
            next(new Error("Authentication is unavailable."));
        }
    });
    io.on("connection", (socket) => {
        if (socket.data.userRole === "admin") {
            socket.join("admins");
        } else if (socket.data.userRole === "user") {
            socket.join("fleet");
        } else {
            for (const deviceId of socket.data.deviceIds ?? []) {
                socket.join(`device:${deviceId}`);
            }
        }

        socket.on("chat:join", async (chatId) => {
            if (typeof chatId !== "string" || !/^[a-f\d]{24}$/i.test(chatId)) {
                socket.emit("chat:error", "Invalid chat.");
                return;
            }
            try {
                const { response } = await requestChat(chatBaseUrl, socket.handshake.auth.token,
                    `/api/chats/${encodeURIComponent(chatId)}/messages?limit=1`);
                if (!response.ok) {
                    socket.emit("chat:error", response.status === 404 ? "Chat not found." : "Could not join chat.");
                    return;
                }
                await socket.join(`chat:${chatId}`);
            } catch (error) {
                console.error("Chat room authorization failed:", error);
                socket.emit("chat:error", "Chat service is unavailable.");
            }
        });

        socket.on("chat:send", async (payload = {}) => {
            const { chatId, content } = payload ?? {};
            if (typeof chatId !== "string" || !/^[a-f\d]{24}$/i.test(chatId)) {
                socket.emit("chat:error", "Invalid chat.");
                return;
            }
            try {
                const { response, payload: result } = await requestChat(chatBaseUrl, socket.handshake.auth.token,
                    `/api/chats/${encodeURIComponent(chatId)}/messages`,
                    { method: "POST", body: JSON.stringify({ content }) });
                if (!response.ok) {
                    socket.emit("chat:error", result.error ?? "Could not send message.");
                    return;
                }
                if (result?.data) {
                    await socket.join(`chat:${chatId}`);
                    io.to(`chat:${chatId}`).emit("chat:message", { chatId, message: result.data });
                }
            } catch (error) {
                console.error("Chat message request failed:", error);
                socket.emit("chat:error", "Chat service is unavailable.");
            }
        });
    });
}
