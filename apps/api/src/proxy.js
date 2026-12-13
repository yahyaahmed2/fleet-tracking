import { createServer, request as httpRequest } from "node:http";

export function createApiServer(
    trackerServiceUrl = process.env.TRACKER_SERVICE_URL ?? "http://localhost:3001"
) {
    const trackerBaseUrl = new URL(trackerServiceUrl);
    if (trackerBaseUrl.protocol !== "http:") {
        throw new Error("TRACKER_SERVICE_URL must use HTTP.");
    }

    const server = createServer((request, response) => {
        const requestTarget = request.url ?? "/";
        if (!requestTarget.startsWith("/") || requestTarget.startsWith("//")) {
            response.writeHead(400, { "content-type": "application/json" });
            response.end(JSON.stringify({ error: "Invalid request path." }));
            return;
        }

        const target = new URL(requestTarget, trackerBaseUrl);
        const proxyRequest = httpRequest(target, {
            method: request.method,
            headers: { ...request.headers, host: target.host }
        }, (proxyResponse) => {
            response.writeHead(proxyResponse.statusCode, proxyResponse.headers);
            proxyResponse.pipe(response);
        });

        proxyRequest.on("error", (error) => {
            console.error("Tracker service request failed:", error);
            if (response.headersSent) {
                response.destroy(error);
                return;
            }
            response.writeHead(502, { "content-type": "application/json" });
            response.end(JSON.stringify({ error: "Tracker service is unavailable." }));
        });

        request.pipe(proxyRequest);
    });

    server.on("upgrade", (request, clientSocket, head) => {
        const requestTarget = request.url ?? "/";
        if (!requestTarget.startsWith("/") || requestTarget.startsWith("//")) {
            clientSocket.end("HTTP/1.1 400 Bad Request\r\nConnection: close\r\n\r\n");
            return;
        }

        const target = new URL(requestTarget, trackerBaseUrl);
        const proxyRequest = httpRequest(target, {
            method: request.method,
            headers: { ...request.headers, host: target.host }
        });

        clientSocket.on("close", () => proxyRequest.destroy());
        proxyRequest.on("upgrade", (proxyResponse, trackerSocket, trackerHead) => {
            clientSocket.write(
                `HTTP/1.1 ${proxyResponse.statusCode} ${proxyResponse.statusMessage}\r\n`
            );
            for (let index = 0; index < proxyResponse.rawHeaders.length; index += 2) {
                clientSocket.write(
                    `${proxyResponse.rawHeaders[index]}: ${proxyResponse.rawHeaders[index + 1]}\r\n`
                );
            }
            clientSocket.write("\r\n");
            if (trackerHead.length > 0) {
                clientSocket.write(trackerHead);
            }
            if (head.length > 0) {
                trackerSocket.write(head);
            }
            clientSocket.on("close", () => trackerSocket.destroy());
            trackerSocket.on("close", () => clientSocket.destroy());
            clientSocket.on("error", () => trackerSocket.destroy());
            trackerSocket.on("error", () => clientSocket.destroy());
            clientSocket.pipe(trackerSocket).pipe(clientSocket);
        });

        proxyRequest.on("response", (proxyResponse) => {
            clientSocket.write(
                `HTTP/1.1 ${proxyResponse.statusCode} ${proxyResponse.statusMessage}\r\n`
            );
            for (let index = 0; index < proxyResponse.rawHeaders.length; index += 2) {
                clientSocket.write(
                    `${proxyResponse.rawHeaders[index]}: ${proxyResponse.rawHeaders[index + 1]}\r\n`
                );
            }
            clientSocket.write("\r\n");
            proxyResponse.pipe(clientSocket);
        });

        proxyRequest.on("error", (error) => {
            console.error("Tracker socket upgrade failed:", error);
            clientSocket.end("HTTP/1.1 502 Bad Gateway\r\nConnection: close\r\n\r\n");
        });

        proxyRequest.end();
    });

    return server;
}
