export const RABBITMQ_URL = process.env.RABBITMQ_URL ?? "amqp://localhost:5672";
export const QUEUE_NAME = "telemetry_queue";
export const DLQ_QUEUE_NAME = "telemetry_dead_letter_queue";
export const SIMULATOR_COMMAND_QUEUE = "simulator_commands";
