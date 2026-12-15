import { getDeviceAccess } from "../services/user-access.service.js";

export async function getAccessContextHandler(request, response) {
    try {
        const deviceIds = await getDeviceAccess(request.user);
        response.json({
            data: {
                userId: request.user.id,
                role: request.user.role,
                deviceIds
            }
        });
    } catch (error) {
        console.error("Failed to determine user access:", error);
        response.status(500).json({ error: "Failed to determine user access." });
    }
}
