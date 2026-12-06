import { createHmac, timingSafeEqual } from "node:crypto";

const TOKEN_LIFETIME_SECONDS = 7 * 24 * 60 * 60;

function getSecret() {
    const secret = process.env.JWT_SECRET;
    if (typeof secret !== "string" || Buffer.byteLength(secret) < 32) {
        throw new Error("JWT_SECRET must be configured with at least 32 bytes.");
    }
    return secret;
}

export function assertJwtSecretConfigured() {
    getSecret();
}

function encode(value) {
    return Buffer.from(JSON.stringify(value)).toString("base64url");
}

function signature(input, secret) {
    return createHmac("sha256", secret).update(input).digest();
}

export function createAccessToken(user) {
    const secret = getSecret();
    const now = Math.floor(Date.now() / 1000);
    const header = encode({ alg: "HS256", typ: "JWT" });
    const payload = encode({
        sub: user.id,
        email: user.email,
        role: user.role,
        iat: now,
        exp: now + TOKEN_LIFETIME_SECONDS
    });
    const content = `${header}.${payload}`;
    return `${content}.${signature(content, secret).toString("base64url")}`;
}

export function verifyAccessToken(token) {
    const secret = getSecret();
    if (typeof token !== "string") {
        return undefined;
    }
    const parts = token.split(".");
    if (parts.length !== 3) {
        return undefined;
    }
    const [encodedHeader, encodedPayload, encodedSignature] = parts;
    const content = `${encodedHeader}.${encodedPayload}`;
    const expectedSignature = signature(content, secret);
    let suppliedSignature;
    let header;
    let payload;
    try {
        suppliedSignature = Buffer.from(encodedSignature, "base64url");
        header = JSON.parse(Buffer.from(encodedHeader, "base64url").toString("utf8"));
        payload = JSON.parse(Buffer.from(encodedPayload, "base64url").toString("utf8"));
    } catch {
        return undefined;
    }
    if (suppliedSignature.length !== expectedSignature.length ||
        !timingSafeEqual(suppliedSignature, expectedSignature) ||
        typeof header !== "object" ||
        header === null ||
        Array.isArray(header) ||
        typeof payload !== "object" ||
        payload === null ||
        Array.isArray(payload) ||
        header.alg !== "HS256" ||
        header.typ !== "JWT" ||
        typeof payload.sub !== "string" ||
        payload.sub.length === 0 ||
        typeof payload.email !== "string" ||
        payload.email.length === 0 ||
        !["user", "admin"].includes(payload.role) ||
        !Number.isInteger(payload.exp) ||
        payload.exp <= Math.floor(Date.now() / 1000)) {
        return undefined;
    }
    return { id: payload.sub, email: payload.email, role: payload.role };
}
