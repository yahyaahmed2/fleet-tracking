import { app } from "./app.js";
import { connectMongo } from "./config/database.js";

const port = Number(process.env.PORT ?? 3002);

async function startUserService() {
    try {
        await connectMongo();
        app.listen(port, "0.0.0.0", () => {
            console.log(`User service listening on port ${port}`);
        });
    } catch (error) {
        console.error("User service failed to start:", error);
        process.exitCode = 1;
    }
}

startUserService();
