import { DeviceModel } from "../models/device.model.js";
import { verifyAccessToken } from "../services/auth-token.service.js";
import { getDeviceAccessFilter } from "../services/device.service.js";

export function createAuthenticationMiddleware(verifyToken = verifyAccessToken) {
    return (request, response, next) => {
        const authorization = request.get("authorization");
        const match = typeof authorization === "string"
            ? /^Bearer ([^\s]+)$/i.exec(authorization)
            : null;
        if (!match) {
            response.status(401).json({ error: "Authentication is required." });
            return;
        }
        try {
            const user = verifyToken(match[1]);
            if (!user) {
                response.status(401).json({ error: "Invalid or expired access token." });
                return;
            }
            request.user = user;
            next();
        } catch (error) {
            console.error("Failed to verify access token:", error);
            response.status(500).json({ error: "Authentication is unavailable." });
        }
    };
}

export const authenticate = createAuthenticationMiddleware();

export function requireAdmin(request, response, next) {
    if (request.user?.role !== "admin") {
        response.status(403).json({ error: "Administrator access is required." });
        return;
    }
    next();
}

export async function setDeviceAccessFilter(request, response, next) {
    try {
        request.deviceAccessFilter = await getDeviceAccessFilter(request.user);
        next();
    } catch (error) {
        console.error("Failed to determine device access:", error);
        response.status(500).json({ error: "Failed to determine device access." });
    }
}

export async function requireOwnedDevice(request, response, next) {
    try {
        const accessFilter = await getDeviceAccessFilter(request.user);
        const device = await DeviceModel.findOne({
            $and: [
                { _id: request.params.id },
                accessFilter
            ]
        }, { _id: 1 }).lean();
        if (!device) {
            response.status(404).json({ error: "Device not found." });
            return;
        }
        next();
    } catch (error) {
        console.error("Failed to verify device access:", error);
        response.status(500).json({ error: "Failed to verify device access." });
    }
}
