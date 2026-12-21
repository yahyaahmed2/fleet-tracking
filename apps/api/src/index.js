import { createApiServer } from "./api-server.js";
import { connectApiRedis } from "./config/redis.js";

const port = Number(process.env.PORT ?? 3000);
const server = createApiServer();

connectApiRedis(server.io)
    .catch((error) => console.error("API Redis unavailable; using local sockets without access cache.", error))
    .finally(() => server.listen(port, "0.0.0.0", () => {
        console.log(`API service listening on port ${port}`);
    }));
