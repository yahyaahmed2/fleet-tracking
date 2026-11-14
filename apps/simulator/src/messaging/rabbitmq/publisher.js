import amqp from 'amqplib';
import { RABBITMQ_URL, QUEUE_NAME } from '../../config/simulator.config.js';

let channel = null;
let reconnectTimer;

function scheduleRabbitMQReconnect() {
    if (reconnectTimer) return;
    console.log('Reconnecting to RabbitMQ in 5s...');
    reconnectTimer = setTimeout(() => {
        reconnectTimer = undefined;
        void connectRabbitMQ();
    }, 5000);
}

export async function connectRabbitMQ() {
    try {
        const connection = await amqp.connect(RABBITMQ_URL);
        const newChannel = await connection.createConfirmChannel();
        await newChannel.assertQueue(QUEUE_NAME, { durable: true });
        channel = newChannel;
        
        const handleClose = () => {
            if (channel !== newChannel) return;
            channel = null;
            scheduleRabbitMQReconnect();
        };
        
        connection.on('close', handleClose);
        newChannel.on('close', handleClose);
        connection.on('error', (error) => console.error('RabbitMQ connection error:', error));
        console.log('Connected to RabbitMQ');
    }
    catch (error) {
        console.error('Failed to connect to RabbitMQ:', error);
        scheduleRabbitMQReconnect();
    }
}

export function getChannel() {
    return channel;
}