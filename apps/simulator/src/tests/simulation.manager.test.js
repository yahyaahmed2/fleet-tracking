import assert from 'node:assert/strict';
import test from 'node:test';
import {
    handleSimulationCommand,
    reconcileTrackerDevices,
    registerInitialDevices
} from '../services/simulation.manager.js';

test('keeps unconfirmed startup devices until Tracker reports them', async () => {
    const id = 'SYNC-STARTUP-DEVICE';
    registerInitialDevices([{ id, imei: 'initial-imei' }]);

    assert.deepEqual(await reconcileTrackerDevices([], []), { added: 0, removed: 0 });
    assert.deepEqual(
        await reconcileTrackerDevices([{ id, imei: 'tracker-imei' }], []),
        { added: 0, removed: 0 }
    );
    assert.deepEqual(await reconcileTrackerDevices([], []), { added: 0, removed: 1 });
});

test('resumes saved simulations from their last reported position', async () => {
    const routeRequests = [];
    const start = { lat: 30.1, lng: 31.2 };
    const end = { lat: 30.3, lng: 31.4 };

    const result = await reconcileTrackerDevices([{
        id: 'SYNC-RESUMED-DEVICE',
        imei: 'resume-imei',
        simulationRoute: { start, end }
    }], [], async (routeStart, routeEnd) => {
        routeRequests.push({ start: routeStart, end: routeEnd });
        return [routeStart, routeEnd];
    });

    assert.deepEqual(result, { added: 1, removed: 0 });
    assert.deepEqual(routeRequests, [{ start, end }]);
});

test('stops a simulation and confirms the stop command', async () => {
    const id = 'SYNC-STOP-DEVICE';
    registerInitialDevices([{ id, imei: 'stop-imei' }]);
    await reconcileTrackerDevices([{ id, imei: 'stop-imei' }], []);
    const acknowledgements = [];
    const replies = [];
    const message = {
        content: Buffer.from(JSON.stringify({ action: 'STOP_SIMULATION', deviceId: id })),
        properties: { replyTo: 'command-results', correlationId: 'stop-1' }
    };
    const channel = {
        ack: (value) => acknowledgements.push(value),
        sendToQueue: (...args) => replies.push(args),
        waitForConfirms: async () => {}
    };

    await handleSimulationCommand(channel, message);

    assert.deepEqual(acknowledgements, [message]);
    assert.equal(JSON.parse(replies[0][1].toString()).success, true);
    assert.deepEqual(await reconcileTrackerDevices([], []), { added: 0, removed: 0 });
});
