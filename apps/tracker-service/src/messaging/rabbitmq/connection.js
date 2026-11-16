import amqp from "amqplib";
import { RABBITMQ_URL, QUEUE_NAME, DLQ_QUEUE_NAME, SIMULATOR_COMMAND_QUEUE } from "../../config/rabbitmq.js";
import { createTelemetryMessageHandler } from "./handler.js";

let rabbitConnected = false;

export function isRabbitConnected() {
    return rabbitConnected;
}

export async function startRabbitConsumer() {
    const connection = await amqp.connect(RABBITMQ_URL);
    
    connection.on("close", () => {
        rabbitConnected = false;
    });
    
    connection.on("error", (error) => {
        console.error("RabbitMQ connection error:", error);
    });
    
    const channel = await connection.createConfirmChannel();
    
    channel.on("close", () => {
        rabbitConnected = false;
    });
    
    await channel.assertQueue(QUEUE_NAME, { durable: true });
    await channel.assertQueue(DLQ_QUEUE_NAME, { durable: true });
    await channel.assertQueue(SIMULATOR_COMMAND_QUEUE, { durable: true });
    channel.prefetch(1);
    
    console.log(`Waiting for telemetry messages in ${QUEUE_NAME}...`);
    await channel.consume(QUEUE_NAME, createTelemetryMessageHandler(channel));
    rabbitConnected = true;
}
