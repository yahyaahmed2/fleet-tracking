import { deviceConfigs } from '../config/simulator.config.js';
import { createSimulatedDevice } from '../models/device.model.js';
import { fetchRoadRoute } from '../services/route.service.js';
import { registerInitialDevices, startSimulationManager } from '../services/simulation.manager.js';

export async function startSimulator() {
    try {
        console.log('Fetching real road routes from OSRM...');
        const devices = await Promise.all(deviceConfigs.map(async (config) => {
            const forwardRoute = await fetchRoadRoute(config.start, config.end);
            return createSimulatedDevice(config, forwardRoute, Date.now());
        }));
        registerInitialDevices(devices);
        
        console.log('Real road routes loaded! Publishing telemetry every 2s...');
        await startSimulationManager();
        
    }
    catch (error) {
        console.error('Failed to start simulator:', error);
    }
}
