import { createServer } from "node:http";
import { app } from "./app.js";
import { connectMongo } from "./config/database.js";
import { connectRedis } from "./config/redis.js";
import { startRabbitConsumer } from "./messaging/rabbitmq/index.js";
import { initializeSocketServer } from "./sockets/socketServer.js";
const PORT = Number(process.env.PORT ?? 3000);
const server = createServer(app);
initializeSocketServer(server);
connectRedis().catch((error) => {
    console.error("Redis cache connection failed; device reads will use MongoDB.", error);
});
server.listen(PORT, "0.0.0.0", () => {
    console.log(`Health endpoint listening on port ${PORT}`);
});
async function startTracker() {
    try {
        await connectMongo();
        await startRabbitConsumer();
    }
    catch (error) {
        console.error("Tracker service error, retrying in 5s...", error);
        setTimeout(startTracker, 5000);
    }
}
startTracker();
