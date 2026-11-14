import { DLQ_QUEUE_NAME } from "../../config/rabbitmq.js";

export function sendToDeadLetterQueue(channel, message, reason) {
    return new Promise((resolve, reject) => {
        channel.sendToQueue(DLQ_QUEUE_NAME, message.content, {
            persistent: true,
            contentType: message.properties.contentType,
            contentEncoding: message.properties.contentEncoding,
            correlationId: message.properties.correlationId,
            messageId: message.properties.messageId,
            headers: {
                ...message.properties.headers,
                "x-dead-letter-reason": reason
            }
        }, (error) => {
            if (error) {
                reject(error);
                return;
            }
            resolve();
        });
    });
}
