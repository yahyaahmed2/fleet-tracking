import { app } from "./app.js";
import { connectMongo } from "./config/database.js";
import { assertJwtSecretConfigured } from "@fleet/shared/src/auth-token.js";

const port = Number(process.env.PORT ?? 3100);

async function startChat() {
    assertJwtSecretConfigured();
    await connectMongo();
    app.listen(port, "0.0.0.0", () => {
        console.log(`Chat service listening on port ${port}`);
    });
}

startChat().catch((error) => {
    console.error("Chat service failed to start:", error);
    process.exit(1);
});
