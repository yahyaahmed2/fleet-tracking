import 'dart:async';

import 'package:client/main.dart';
import 'package:client/tracker_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class _FakeTrackerApi implements TrackerApi {
  _FakeTrackerApi(this.fetch, {this.history = const []});

  final Future<List<FleetDevice>> Function() fetch;
  final List<FleetHistoryPoint> history;

  @override
  Future<List<FleetDevice>> fetchDevices() => fetch();

  @override
  Future<List<FleetHistoryPoint>> fetchHistory(
    String deviceId, {
    required DateTime from,
    required DateTime to,
    int limit = 1000,
  }) async => history;
}

FleetDevice _device() => FleetDevice(
  id: 'TRK-0001',
  name: 'Truck 01',
  latitude: 30.0444,
  longitude: 31.2357,
  lastSeenAt: DateTime.parse('2026-11-05T09:15:02Z'),
);

FleetDevice _secondDevice() => FleetDevice(
  id: 'TRK-0002',
  name: 'Van 02',
  latitude: 30.1,
  longitude: 31.3,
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

  testWidgets('search filters vehicles and map markers by name or ID', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: FleetMapPage(
          api: _FakeTrackerApi(() async => [_device(), _secondDevice()]),
          enableSocket: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final search = find.byType(TextField);
    await tester.enterText(search, 'trk-0002');
    await tester.pumpAndSettle();

    expect(find.text('Van 02'), findsOneWidget);
    expect(find.text('Truck 01'), findsNothing);
    expect(
      tester
          .widget<GoogleMap>(find.byType(GoogleMap))
          .markers
          .map((marker) => marker.markerId.value),
      ['TRK-0002'],
    );

    await tester.enterText(search, 'truck');
    await tester.pumpAndSettle();

    expect(find.text('Truck 01'), findsOneWidget);
    expect(find.text('Van 02'), findsNothing);
  });

  testWidgets('selecting a vehicle starts follow mode and can stop it', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: FleetMapPage(
          api: _FakeTrackerApi(() async => [_device()]),
          enableSocket: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Truck 01'));
    await tester.pumpAndSettle();
    expect(find.text('Stop following'), findsOneWidget);

    await tester.tap(find.text('Stop following'));
    await tester.pumpAndSettle();
    expect(find.text('Stop following'), findsNothing);
  });

  testWidgets('selecting a vehicle draws its history route', (tester) async {
    final api = _FakeTrackerApi(
      () async => [_device()],
      history: const [
        FleetHistoryPoint(latitude: 30.04, longitude: 31.23),
        FleetHistoryPoint(latitude: 30.05, longitude: 31.24),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(home: FleetMapPage(api: api, enableSocket: false)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Truck 01'));
    await tester.pumpAndSettle();

    final map = tester.widget<GoogleMap>(find.byType(GoogleMap));
    expect(map.polylines.single.points, const [
      LatLng(30.04, 31.23),
      LatLng(30.05, 31.24),
    ]);
    expect(
      map.markers.map((marker) => marker.markerId.value),
      containsAll(['history-start', 'history-end']),
    );
  });
}
