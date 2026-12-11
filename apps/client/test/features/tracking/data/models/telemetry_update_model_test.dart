import 'package:client/src/features/tracking/data/models/telemetry_update_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uses defaults for malformed optional telemetry fields', () {
    final update = TelemetryUpdateModel.fromSocketPayload({
      'deviceId': 'TRK-1',
      'lat': 30,
      'lng': 31,
      'speed': 'fast',
      'heading': <String>[],
      'ignition': 'on',
      'battery': 'full',
      'recordedAt': 123,
    });

    expect(update, isNotNull);
    expect(update!.speed, 0);
    expect(update.heading, 0);
    expect(update.ignition, isFalse);
    expect(update.battery, 0);
    expect(update.recordedAt, isNull);
  });
}
