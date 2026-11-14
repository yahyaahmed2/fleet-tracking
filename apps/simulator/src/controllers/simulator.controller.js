import { deviceConfigs, QUEUE_NAME } from '../config/simulator.config.js';
import { createSimulatedDevice, createTelemetryBatch } from '../models/device.model.js';
import { fetchRoadRoute } from '../services/route.service.js';
import { connectRabbitMQ, getChannel } from '../messaging/rabbitmq/publisher.js';

export async function startSimulator() {
    try {
        console.log('Fetching real road routes from OSRM...');
        const devices = await Promise.all(deviceConfigs.map(async (config) => {
            const forwardRoute = await fetchRoadRoute(config.start, config.end);
            return createSimulatedDevice(config, forwardRoute, Date.now());
        }));
        
        console.log('Real road routes loaded! Publishing telemetry every 2s...');
        await connectRabbitMQ();
        
        let publishing = false;
        let pendingBatch;
        let lastSimulationUpdate = Date.now();
        
        setInterval(async () => {
            if (publishing) return;
            const activeChannel = getChannel();
            if (!activeChannel) return;
            
            publishing = true;
            try {
                if (!pendingBatch) {
                    const now = Date.now();
                    const elapsedSeconds = (now - lastSimulationUpdate) / 1000;
                    pendingBatch = createTelemetryBatch(devices, now, elapsedSeconds);
                    lastSimulationUpdate = now;
                }
                for (const message of pendingBatch) {
                    activeChannel.sendToQueue(QUEUE_NAME, message, { persistent: true });
                }
                await activeChannel.waitForConfirms();
                pendingBatch = undefined;
            }
            catch (error) {
                console.error('Telemetry batch was not confirmed; it will be retried:', error);
            }
            finally {
                publishing = false;
            }
        }, 2000);
    }
    catch (error) {
        console.error('Failed to start simulator:', error);
    }
}