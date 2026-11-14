import { getDevices } from "../services/device.service.js";

export async function getDevicesHandler(_request, response) {
    try {
        const devices = await getDevices();
        response.json({ data: devices });
    }
    catch (error) {
        console.error("Failed to fetch devices:", error);
        response.status(500).json({ error: "Failed to fetch devices." });
    }
}
