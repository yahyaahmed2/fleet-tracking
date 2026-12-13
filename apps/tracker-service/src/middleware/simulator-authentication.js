import { timingSafeEqual } from "node:crypto";

export function createSimulatorAuthentication(
    getExpectedToken = () => process.env.SIMULATOR_SERVICE_TOKEN
) {
    return (request, response, next) => {
        const expectedToken = getExpectedToken();
        if (typeof expectedToken !== "string" || expectedToken.length < 32) {
            console.error("Simulator service authentication is not configured.");
            response.status(503).json({
                error: "Simulator service authentication is unavailable."
            });
            return;
        }

        const authorization = request.get("authorization");
        const match = typeof authorization === "string"
            ? /^Bearer ([^\s]+)$/i.exec(authorization)
            : null;
        const expected = Buffer.from(expectedToken);
        const provided = Buffer.from(match?.[1] ?? "");
        if (provided.length !== expected.length || !timingSafeEqual(provided, expected)) {
            response.status(401).json({ error: "Simulator service authentication is required." });
            return;
        }

        next();
    };
}

export const authenticateSimulator = createSimulatorAuthentication();
