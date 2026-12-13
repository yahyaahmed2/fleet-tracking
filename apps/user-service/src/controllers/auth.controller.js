import { loginUser, registerUser } from "../services/auth.service.js";

function validateCredentials(request, response) {
    const email = typeof request.body?.email === "string"
        ? request.body.email.trim().toLowerCase()
        : "";
    const password = request.body?.password;
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) ||
        typeof password !== "string" ||
        password.length < 8 ||
        password.length > 256) {
        response.status(400).json({
            error: "Provide a valid email and a password between 8 and 256 characters."
        });
        return undefined;
    }
    return { email, password };
}

export async function registerHandler(request, response) {
    const credentials = validateCredentials(request, response);
    if (!credentials) {
        return;
    }
    const invitationCode = request.body?.invitationCode;
    if (invitationCode !== undefined &&
        (typeof invitationCode !== "string" || invitationCode.length < 8 || invitationCode.length > 256)) {
        response.status(400).json({ error: "Invitation code must be between 8 and 256 characters." });
        return;
    }
    try {
        const session = await registerUser(credentials.email, credentials.password, invitationCode);
        if (session.invalidInvitation) {
            response.status(400).json({ error: "Invalid invitation code." });
            return;
        }
        if (session.invitationUsed) {
            response.status(409).json({ error: "Invitation code has already been used." });
            return;
        }
        response.status(201).json(session);
    } catch (error) {
        if (error?.code === 11000) {
            response.status(409).json({ error: "An account with this email already exists." });
            return;
        }
        console.error("Failed to register user:", error);
        return response.status(500).json({
            error: "Failed to create account.",
            details: process.env.NODE_ENV === "development"
                ? error.message
                : undefined
        });
    }
}

export async function loginHandler(request, response) {
    const credentials = validateCredentials(request, response);
    if (!credentials) {
        return;
    }
    try {
        const session = await loginUser(credentials.email, credentials.password);
        if (!session) {
            response.status(401).json({ error: "Invalid email or password." });
            return;
        }
        response.json(session);
    } catch (error) {
        console.error("Failed to log in user:", error);
        response.status(500).json({ error: "Failed to log in." });
    }
}
