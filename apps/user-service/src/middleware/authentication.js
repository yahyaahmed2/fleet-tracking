import { verifyAccessToken } from "@fleet/shared/src/auth-token.js";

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
