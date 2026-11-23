export class SimulatorError extends Error {
    constructor(message, { stage, deviceId, operation, cause } = {}) {
        super(message, { cause });
        this.name = 'SimulatorError';
        this.stage = stage;
        this.deviceId = deviceId;
        this.operation = operation;
    }
}

function describeError(error) {
    if (!error) return null;

    const details = {
        name: error.name,
        message: error.message,
        code: error.code,
    };

    if (error.cause) {
        details.cause = describeError(error.cause);
    }
    if (error.stack) {
        details.stack = error.stack;
    }

    return details;
}

export function handleSimulatorError(error, context = {}, options = {}) {
    const report = {
        timestamp: new Date().toISOString(),
        component: 'simulator',
        stage: context.stage ?? error?.stage ?? 'unknown',
        operation: context.operation ?? error?.operation ?? 'startSimulator',
        deviceId: context.deviceId ?? error?.deviceId,
        error: describeError(error),
    };

    console.error('[Simulator startup failed]', JSON.stringify(report, null, 2));
    if (options.exitCode !== false) {
        process.exitCode = 1;
    }
}
