import schedule from 'node-schedule';
import { DEVICE_SYNC_SCHEDULE, deviceConfigs } from '../config/simulator.config.js';
import { reconcileTrackerDevices } from './simulation.manager.js';
import { fetchTrackerDevices } from './tracker.service.js';

let syncInProgress = false;

async function syncDevicesFromTracker() {
    if (syncInProgress) {
        return;
    }

    syncInProgress = true;
    try {
        const devices = await fetchTrackerDevices();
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
