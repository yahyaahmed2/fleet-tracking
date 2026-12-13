import assert from 'node:assert/strict';
import test from 'node:test';
import {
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
