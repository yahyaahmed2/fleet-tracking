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
        console.info(`[socket:${socket.id}] authentication started`);
        try {
            const access = await getAccessContext(
                userBaseUrl,
                `Bearer ${socket.handshake.auth?.token ?? ""}`
            );
            if (access.status !== 200 || !access.userId) {
                console.warn(`[socket:${socket.id}] authentication rejected (status ${access.status})`);
                next(new Error(access.body?.error ?? "Authentication is required."));
                return;
            }
            socket.data.userRole = access.role;
            socket.data.deviceIds = access.deviceIds;
            console.info(`[socket:${socket.id}] authenticated (role ${access.role})`);
            next();
        } catch (error) {
            console.error(`[socket:${socket.id}] authentication failed:`, error);
            next(new Error("Authentication is unavailable."));
        }
    });
    io.on("connection", (socket) => {
        socket.onAny((event) => {
            console.info(`[socket:${socket.id}] received event "${event}"`);
        });
        socket.onAnyOutgoing((event) => {
            console.info(`[socket:${socket.id}] emitted event "${event}"`);
        });

        if (socket.data.userRole === "admin") {
            socket.join("admins");
            console.info(`[socket:${socket.id}] joined room "admins"`);
        } else if (socket.data.userRole === "user") {
            socket.join("fleet");
            console.info(`[socket:${socket.id}] joined room "fleet"`);
        } else {
            for (const deviceId of socket.data.deviceIds ?? []) {
                socket.join(`device:${deviceId}`);
            }
            console.info(`[socket:${socket.id}] joined ${socket.data.deviceIds?.length ?? 0} device room(s)`);
        }

        socket.on("chat:join", async (chatId) => {
            if (typeof chatId !== "string" || !/^[a-f\d]{24}$/i.test(chatId)) {
                console.warn(`[socket:${socket.id}] chat:join rejected (invalid chat id)`);
                socket.emit("chat:error", "Invalid chat.");
                return;
            }
            console.info(`[socket:${socket.id}] authorizing chat:join for "${chatId}"`);
            try {
                const { response } = await requestChat(chatBaseUrl, socket.handshake.auth.token,
                    `/api/chats/${encodeURIComponent(chatId)}/messages?limit=1`);
                if (!response.ok) {
                    console.warn(`[socket:${socket.id}] chat:join authorization failed for "${chatId}" (status ${response.status})`);
                    socket.emit("chat:error", response.status === 404 ? "Chat not found." : "Could not join chat.");
                    return;
                }
                await socket.join(`chat:${chatId}`);
                console.info(`[socket:${socket.id}] joined chat room "${chatId}"`);
            } catch (error) {
                console.error(`[socket:${socket.id}] chat:join failed for "${chatId}":`, error);
                socket.emit("chat:error", "Chat service is unavailable.");
            }
        });

        socket.on("chat:leave", async (chatId) => {
            if (typeof chatId !== "string" || !/^[a-f\d]{24}$/i.test(chatId)) {
                console.warn(`[socket:${socket.id}] chat:leave rejected (invalid chat id)`);
                return;
            }
            try {
                await socket.leave(`chat:${chatId}`);
                console.info(`[socket:${socket.id}] left chat room "${chatId}"`);
            } catch (error) {
                console.error(`[socket:${socket.id}] chat:leave failed for "${chatId}":`, error);
                socket.emit("chat:error", "Could not leave chat.");
            }
        });

        socket.on("chat:send", async (payload = {}) => {
            const { chatId, content } = payload ?? {};
            if (typeof chatId !== "string" || !/^[a-f\d]{24}$/i.test(chatId)) {
                console.warn(`[socket:${socket.id}] chat:send rejected (invalid chat id)`);
                socket.emit("chat:error", "Invalid chat.");
                return;
            }
            console.info(`[socket:${socket.id}] sending chat message to "${chatId}" (content length: ${typeof content === "string" ? content.length : "invalid"})`);
            try {
                const { response, payload: result } = await requestChat(chatBaseUrl, socket.handshake.auth.token,
                    `/api/chats/${encodeURIComponent(chatId)}/messages`,
                    { method: "POST", body: JSON.stringify({ content }) });
                if (!response.ok) {
                    console.warn(`[socket:${socket.id}] chat:send failed for "${chatId}" (status ${response.status})`);
                    socket.emit("chat:error", result.error ?? "Could not send message.");
                    return;
                }
                if (result?.data) {
                    await socket.join(`chat:${chatId}`);
                    io.to(`chat:${chatId}`).emit("chat:message", { chatId, message: result.data });
                    console.info(`[socket:${socket.id}] chat message persisted and broadcast to "${chatId}"`);
                } else {
                    console.warn(`[socket:${socket.id}] chat:send succeeded without a message payload for "${chatId}"`);
                }
            } catch (error) {
                console.error(`[socket:${socket.id}] chat:send failed for "${chatId}":`, error);
                socket.emit("chat:error", "Chat service is unavailable.");
            }
        });

        socket.on("disconnect", (reason) => {
            console.info(`[socket:${socket.id}] disconnected (reason: ${reason})`);
        });
    });
}
