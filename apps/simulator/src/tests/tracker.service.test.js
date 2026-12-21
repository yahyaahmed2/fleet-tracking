import assert from 'node:assert/strict';
import test from 'node:test';
import { fetchTrackerDevices } from '../services/tracker.service.js';

const serviceToken = 'simulator-service-token-that-is-long-enough';

test('fetches Tracker device identities using the service token', async () => {
    let requestUrl;
    let requestOptions;
    const devices = await fetchTrackerDevices({
        fetchImpl: async (url, options) => {
            requestUrl = url;
            requestOptions = options;
            return {
                ok: true,
                status: 200,
                json: async () => ({
                    data: [
                        {
                            id: 'TRK-0001',
                            imei: '356938035643809',
                            simulationRoute: {
                                start: { lat: 30.04, lng: 31.23 },
                                end: { lat: 30.07, lng: 31.26 }
                            }
                        }
                    ]
                })
            };
        },
        trackerServiceUrl: 'http://tracker:3001',
        serviceToken
    });

    assert.equal(requestUrl.href, 'http://tracker:3001/internal/simulator/devices');
    assert.equal(requestOptions.headers.authorization, `Bearer ${serviceToken}`);
    assert.deepEqual(devices, [{
        id: 'TRK-0001',
        imei: '356938035643809',
        simulationRoute: {
            start: { lat: 30.04, lng: 31.23 },
            end: { lat: 30.07, lng: 31.26 }
        }
    }]);
});

test('rejects an invalid Tracker device response', async () => {
    await assert.rejects(
        fetchTrackerDevices({
            fetchImpl: async () => ({
                ok: true,
                status: 200,
                json: async () => ({ data: [{ id: 'TRK-0001' }] })
            }),
            trackerServiceUrl: 'http://tracker:3001',
            serviceToken
        }),
        /invalid identity fields/
    );
});

test('rejects an invalid saved simulation route', async () => {
    await assert.rejects(
        fetchTrackerDevices({
            fetchImpl: async () => ({
                ok: true,
                status: 200,
                json: async () => ({
                    data: [{
                        id: 'TRK-0001',
                        imei: '356938035643809',
                        simulationRoute: {
                            start: { lat: 91, lng: 31 },
                            end: { lat: 30, lng: 31 }
                        }
                    }]
                })
            }),
            trackerServiceUrl: 'http://tracker:3001',
            serviceToken
        }),
        /invalid simulation route/
    );
});
