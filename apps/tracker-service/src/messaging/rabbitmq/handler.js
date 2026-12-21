import { TelemetrySchema } from "@fleet/shared";
import { evaluateGeofences } from "../../services/geofence-monitor.service.js";
import { isDuplicateMessageError, saveTelemetry } from "../../services/telemetry.service.js";
import { broadcastGeofenceAlert, broadcastTelemetryUpdate } from "../../sockets/apiSocketClient.js";
import { sendToDeadLetterQueue } from "./publisher.js";

export function createTelemetryMessageHandler(channel, dependencies = {}) {
    const persistTelemetry = dependencies.saveTelemetry ?? saveTelemetry;
    const broadcastUpdate = dependencies.broadcastTelemetryUpdate ?? broadcastTelemetryUpdate;
    const evaluate = dependencies.evaluateGeofences ?? evaluateGeofences;
    const broadcastAlert = dependencies.broadcastGeofenceAlert ?? broadcastGeofenceAlert;
    const isDuplicate = dependencies.isDuplicateMessageError ?? isDuplicateMessageError;
    const sendToDlq = dependencies.sendToDeadLetterQueue ?? ((message, reason) => sendToDeadLetterQueue(channel, message, reason));
    
    return async (msg) => {
        if (msg === null) {
            return;
        }
        let telemetry;
        const processGeofences = async () => {
            const events = await evaluate(telemetry);
            for (const event of events) {
                await broadcastAlert(event);
            }
        };
        try {
            let rawData;
            try {
                rawData = JSON.parse(msg.content.toString());
            }
            catch (error) {
                console.error("Invalid JSON telemetry payload:", error);
                await sendToDlq(msg, "invalid-json");
                channel.ack(msg);
                return;
            }
            const validationResult = TelemetrySchema.safeParse(rawData);
            if (!validationResult.success) {
                console.error("Invalid telemetry payload:", validationResult.error.format());
                await sendToDlq(msg, "schema-validation-failed");
                channel.ack(msg);
                return;
            }
            telemetry = validationResult.data;
            const result = await persistTelemetry(telemetry);
            if (result?.deleted) {
                channel.ack(msg);
                return;
            }
            await processGeofences();
            await broadcastUpdate(telemetry);
            channel.ack(msg);
        }
        catch (error) {
            if (isDuplicate(error)) {
                console.warn("Duplicate telemetry message; acknowledging it.");
                try {
                    await processGeofences();
                    channel.ack(msg);
                }
                catch (geofenceError) {
                    console.error("Error processing geofence transitions for duplicate telemetry:", geofenceError);
                    channel.nack(msg, false, true);
                }
                return;
            }
            console.error("Error processing message:", error);
            channel.nack(msg, false, true);
        }
    };
}
