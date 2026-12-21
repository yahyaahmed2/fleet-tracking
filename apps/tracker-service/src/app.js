import express from "express";
import cors from "cors";
import { apiRouter } from "./routes/index.js";
import { healthRouter } from "./routes/health.routes.js";
import { internalRouter } from "./routes/internal.routes.js";

export const app = express();

app.use(cors({ origin: process.env.API_CORS_ORIGIN ?? "*" }));
app.use(express.json());
app.use("/api", apiRouter);
app.use("/internal", internalRouter);
app.use(healthRouter);
