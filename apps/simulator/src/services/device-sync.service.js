import schedule from 'node-schedule';
import { DEVICE_SYNC_SCHEDULE, deviceConfigs } from '../config/simulator.config.js';
import { reconcileTrackerDevices } from './simulation.manager.js';
import { fetchTrackerDevices } from './tracker.service.js';
import { redisClient } from '../config/redis.js';

let syncInProgress = false;
const DEVICE_CACHE_KEY = 'simulator:tracker-devices:v1';

async function getDeviceSnapshot() {
    try {
        const devices = await fetchTrackerDevices();
        if (redisClient.isReady) {
            try {
                await redisClient.set(DEVICE_CACHE_KEY, JSON.stringify(devices), { EX: 120 });
            } catch (error) {
                console.error('Could not cache Tracker devices in Redis:', error);
            }
        }
        return devices;
    } catch (error) {
        if (redisClient.isReady) {
            const cached = await redisClient.get(DEVICE_CACHE_KEY);
            if (cached) {
                console.warn('Using cached Tracker devices after sync request failed.');
                return JSON.parse(cached);
            }
        }
        throw error;
    }
}

async function syncDevicesFromTracker() {
    if (syncInProgress) {
        return;
    }

    syncInProgress = true;
    try {
        const devices = await getDeviceSnapshot();
        const { added, removed } = await reconcileTrackerDevices(devices, deviceConfigs);
        console.log(
            `Synchronized ${devices.length} Tracker device(s); added ${added} and removed ${removed} simulation(s).`
        );
    } catch (error) {
        console.error('Could not synchronize simulator devices from Tracker:', error);
    } finally {
        syncInProgress = false;
    }
}

export async function startDeviceSyncScheduler() {
    await syncDevicesFromTracker();
    const job = schedule.scheduleJob(DEVICE_SYNC_SCHEDULE, () => {
        void syncDevicesFromTracker();
    });
    if (!job) {
        throw new Error('Node Schedule could not register the Tracker device sync job.');
    }
    return job;
}
