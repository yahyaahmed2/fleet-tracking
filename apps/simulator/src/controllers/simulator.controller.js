import { deviceConfigs } from '../config/simulator.config.js';
import { createSimulatedDevice } from '../models/device.model.js';
import { fetchRoadRoute } from '../services/route.service.js';
import {
    registerInitialDevices,
    startSimulationManager
} from '../services/simulation.manager.js';
import { startDeviceSyncScheduler } from '../services/device-sync.service.js';
import { connectRedis } from '../config/redis.js';
import { SimulatorError, handleSimulatorError } from '../utils/simulator-error-handler.js';

function validateDeviceConfig(config) {
    if (!config || !config.id) {
        throw new SimulatorError('Device configuration is missing an id.', {
            stage: 'configuration',
            operation: 'validateDeviceConfig',
        });
    }
    if (!config.imei) {
        throw new SimulatorError(`Device ${config.id} is missing an IMEI.`, {
            stage: 'configuration',
            deviceId: config.id,
            operation: 'validateDeviceConfig',
        });
    }
    for (const endpointName of ['start', 'end']) {
        const endpoint = config[endpointName];
        if (!endpoint ||
            !Number.isFinite(endpoint.lat) ||
            !Number.isFinite(endpoint.lng)) {
            throw new SimulatorError(`Device ${config.id} has an invalid ${endpointName} coordinate.`, {
                stage: 'configuration',
                deviceId: config.id,
                operation: 'validateDeviceConfig',
            });
        }
    }
}

export async function startSimulator() {
    try {
        try {
            await connectRedis();
        } catch (error) {
            console.error('Simulator Redis unavailable; device sync will use Tracker directly.', error);
        }
        console.log('Fetching real road routes from OSRM...');
        if (!Array.isArray(deviceConfigs) || deviceConfigs.length === 0) {
            throw new SimulatorError('No simulator devices are configured.', {
                stage: 'configuration',
                operation: 'loadDeviceConfigurations',
            });
        }

        const routeResults = await Promise.allSettled(deviceConfigs.map(async (config) => {
            validateDeviceConfig(config);
            console.log(`Fetching route for device ${config.id}...`);
            let forwardRoute;
            try {
                forwardRoute = await fetchRoadRoute(config.start, config.end);
            } catch (error) {
                throw new SimulatorError(`Could not fetch the OSRM route for device ${config.id}.`, {
                    stage: 'route',
                    deviceId: config.id,
                    operation: 'fetchRoadRoute',
                    cause: error,
                });
            }
            if (!Array.isArray(forwardRoute) || forwardRoute.length < 2) {
                throw new SimulatorError(`OSRM returned an unusable route for device ${config.id}.`, {
                    stage: 'route',
                    deviceId: config.id,
                    operation: 'fetchRoadRoute',
                });
            }
            return createSimulatedDevice(config, forwardRoute, Date.now());
        }));

        const devices = [];
        for (let index = 0; index < routeResults.length; index += 1) {
            const result = routeResults[index];
            const config = deviceConfigs[index];
            if (result.status === 'fulfilled') {
                devices.push(result.value);
                continue;
            }

            const error = result.reason instanceof Error
                ? result.reason
                : new Error(String(result.reason));
            handleSimulatorError(error, {
                stage: error.stage ?? 'route',
                operation: error.operation ?? 'initializeDevice',
                deviceId: config?.id,
            }, { exitCode: false });
        }

        if (devices.length === 0) {
            throw new SimulatorError('No devices could be initialized; simulator startup cannot continue.', {
                stage: 'device_initialization',
                operation: 'initializeDevices',
            });
        }

        try {
            registerInitialDevices(devices);
        } catch (error) {
            throw new SimulatorError(`Could not register ${devices.length} initialized device(s).`, {
                stage: 'device_registration',
                operation: 'registerInitialDevices',
                cause: error,
            });
        }
        
        console.log('Real road routes loaded! Publishing telemetry every 2s...');
        try {
            await startSimulationManager();
        } catch (error) {
            throw new SimulatorError('The simulator manager could not start or connect to RabbitMQ.', {
                stage: 'simulation_manager',
                operation: 'startSimulationManager',
                cause: error,
            });
        }

        try {
            await startDeviceSyncScheduler();
        } catch (error) {
            throw new SimulatorError('Could not start periodic Tracker device synchronization.', {
                stage: 'device_synchronization',
                operation: 'startDeviceSyncScheduler',
                cause: error,
            });
        }
    }
    catch (error) {
        handleSimulatorError(error, {
            stage: error?.stage ?? 'startup',
            operation: error?.operation ?? 'startSimulator',
            deviceId: error?.deviceId,
        });
    }
}
