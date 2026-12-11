import { createServer } from "node:http";
import { app } from "./app.js";
import { connectMongo } from "./config/database.js";
import { connectRedis } from "./config/redis.js";
import { assertJwtSecretConfigured } from "../../tracker-service/src/services/auth-token.service.js";
import { initializeSocketServer } from "./sockets/socketServer.js";

const port = Number(process.env.PORT ?? 3100);

async function startChat() {
    assertJwtSecretConfigured();
    await connectMongo();
    await connectRedis();

    const server = createServer(app);
    initializeSocketServer(server);
    server.listen(port, "0.0.0.0", () => {
        console.log(`Chat service listening on port ${port}`);
    });
}

startChat().catch((error) => {
    console.error("Chat service failed to start:", error);
    process.exit(1);
});
