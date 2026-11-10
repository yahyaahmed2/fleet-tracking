import 'dart:async';

import 'package:client/main.dart';
import 'package:client/tracker_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeTrackerApi implements TrackerApi {
  _FakeTrackerApi(this.fetch);

  final Future<List<FleetDevice>> Function() fetch;

  @override
  Future<List<FleetDevice>> fetchDevices() => fetch();
}

FleetDevice _device() => FleetDevice(
  id: 'TRK-0001',
  name: 'Truck 01',
  latitude: 30.0444,
  longitude: 31.2357,
  lastSeenAt: DateTime.parse('2026-11-05T09:15:02Z'),
);

void main() {
  testWidgets('shows loading state and then devices from the API', (
    tester,
  ) async {
    final response = Completer<List<FleetDevice>>();
    await tester.pumpWidget(
      MaterialApp(
        home: FleetMapPage(
          api: _FakeTrackerApi(() => response.future),
          enableSocket: false,
        ),
      ),
    );

    expect(find.text('FLEET LIVE'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Loading devices...'), findsWidgets);

    response.complete([_device()]);
    await tester.pumpAndSettle();

    expect(find.text('Truck 01'), findsOneWidget);
    expect(find.textContaining('TRK-0001'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('shows a retry action when device loading fails', (tester) async {
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: FleetMapPage(
          api: _FakeTrackerApi(() async {
            attempts++;
            if (attempts == 1) throw Exception('service unavailable');
            return [_device()];
          }),
          enableSocket: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Unable to load devices'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.text('Truck 01'), findsOneWidget);
    expect(find.textContaining('Unable to load devices'), findsNothing);
  });
}
