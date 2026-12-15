import cors from "cors";
import express from "express";
import { internalRouter } from "./routes/internal.routes.js";
import { apiRouter } from "./routes/index.js";

export const app = express();

app.use(cors({ origin: process.env.API_CORS_ORIGIN ?? "*" }));
app.use(express.json());
app.use("/api", apiRouter);
app.use("/internal", internalRouter);
app.get("/health", (_request, response) => response.json({ status: "ok" }));
