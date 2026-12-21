import { randomUUID } from "node:crypto";
import amqp from "amqplib";
import {
    RABBITMQ_URL,
    SIMULATOR_COMMAND_QUEUE
} from "../config/rabbitmq.js";

const COMMAND_TIMEOUT_MS = 10000;
const pendingCommands = new Map();
let commandChannelPromise;

async function getCommandChannel() {
    if (!commandChannelPromise) {
        commandChannelPromise = amqp.connect(RABBITMQ_URL).then(async (connection) => {
            const channel = await connection.createConfirmChannel();
            await channel.assertQueue(SIMULATOR_COMMAND_QUEUE, { durable: true });
            const resultQueue = await channel.assertQueue("", {
                exclusive: true,
                autoDelete: true
            });
            await channel.consume(resultQueue.queue, (message) => {
                if (!message) {
                    return;
                }
                const pending = pendingCommands.get(message.properties.correlationId);
                if (pending) {
                    pendingCommands.delete(message.properties.correlationId);
                    clearTimeout(pending.timeout);
                    try {
                        const result = JSON.parse(message.content.toString());
                        if (result.success) {
                            pending.resolve();
                        } else {
                            pending.reject(new Error(result.error ?? "Simulator command failed."));
                        }
                    } catch (error) {
                        pending.reject(error);
                    }
                }
                channel.ack(message);
            });
            return { channel, resultQueue: resultQueue.queue };
        }).catch((error) => {
            commandChannelPromise = undefined;
            throw error;
        });
    }
    return commandChannelPromise;
}

export async function sendSimulatorCommand(command, waitForResult = false) {
    const { channel, resultQueue } = await getCommandChannel();
    const correlationId = waitForResult ? randomUUID() : undefined;
    let responsePromise;
    if (correlationId) {
        responsePromise = new Promise((resolve, reject) => {
            const timeout = setTimeout(() => {
                pendingCommands.delete(correlationId);
                reject(new Error("Timed out waiting for the simulator."));
            }, COMMAND_TIMEOUT_MS);
            pendingCommands.set(correlationId, { resolve, reject, timeout });
        });
    }

    try {
        channel.sendToQueue(
            SIMULATOR_COMMAND_QUEUE,
            Buffer.from(JSON.stringify(command)),
            {
                persistent: true,
                ...(correlationId && {
                    correlationId,
                    replyTo: resultQueue
                })
            }
        );
        await channel.waitForConfirms();
    } catch (error) {
        if (correlationId) {
            const pending = pendingCommands.get(correlationId);
            if (pending) {
                clearTimeout(pending.timeout);
                pendingCommands.delete(correlationId);
            }
        }
        throw error;
    }

    if (responsePromise) {
        await responsePromise;
    }
}
