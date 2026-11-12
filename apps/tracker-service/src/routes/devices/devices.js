import { Router } from "express";
import { getDevices } from "../../mongodb/index.js";
export const devicesRouter = Router();
devicesRouter.get("/devices", async (_request, response) => {
    try {
        const devices = await getDevices();
        response.json({ data: devices });
    }
    catch (error) {
        console.error("Failed to fetch devices:", error);
        response.status(500).json({ error: "Failed to fetch devices." });
    }
});
