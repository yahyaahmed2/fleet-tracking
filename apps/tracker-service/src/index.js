import { createServer } from "node:http";
import express from "express";
import cors from "cors";
import { isMongoConnected, connectMongo } from "./mongodb/index.js";
import { isRabbitConnected, startRabbitConsumer } from "./rabbitmq/index.js";
import { initializeSocketServer } from "./sockets/index.js";
import { apiRouter } from "./routes/index.js";
const PORT = Number(process.env.PORT ?? 3000);
const app = express();
app.use(cors({ origin: process.env.API_CORS_ORIGIN ?? "*" }));
app.use("/api", apiRouter);
app.get("/health", (_request, response) => {
    const mongoConnected = isMongoConnected();
    const rabbitConnected = isRabbitConnected();
    const healthy = mongoConnected && rabbitConnected;
    response.status(healthy ? 200 : 503).json({
        status: healthy ? "ok" : "unhealthy",
        mongodb: mongoConnected ? "connected" : "disconnected",
        rabbitmq: rabbitConnected ? "connected" : "disconnected"
    });
});
const server = createServer(app);
initializeSocketServer(server);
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
