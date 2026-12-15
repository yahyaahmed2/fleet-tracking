import 'dart:async';

import 'package:either_dart/either.dart';
import 'package:dio/dio.dart';
import 'package:client/main.dart';
import 'package:client/src/core/errors/failure.dart';
import 'package:client/src/core/network/socket/socket_service.dart';
import 'package:client/src/core/network/socket/socket_state.dart';
import 'package:client/src/features/admin_users/data/models/admin_user_model.dart';
import 'package:client/src/features/chat/data/chat_remote_data_source.dart';
import 'package:client/src/features/devices/domain/entities/fleet_device.dart';
import 'package:client/src/features/geofences/domain/entities/fleet_geofence.dart';
import 'package:client/src/features/history/domain/entities/fleet_history_point.dart';
import 'package:client/src/core/domain/entities/geo_point.dart';
import 'package:client/src/features/geofences/domain/entities/geofence_event.dart';
import 'package:client/src/features/tracking/domain/entities/telemetry_update.dart';
import 'package:client/src/features/tracking/domain/entities/tracker_connection_status.dart';
import 'package:client/src/features/devices/domain/repositories/devices_repository.dart';
import 'package:client/src/features/history/domain/repositories/history_repository.dart';
import 'package:client/src/features/geofences/domain/repositories/geofences_repository.dart';
import 'package:client/src/features/tracking/domain/repositories/telemetry_repository.dart';
import 'package:client/src/features/devices/domain/use_cases/add_simulated_device.dart';
import 'package:client/src/features/devices/domain/use_cases/fetch_fleet_devices.dart';
import 'package:client/src/features/history/domain/use_cases/fetch_fleet_history.dart';
import 'package:client/src/features/history/domain/use_cases/fetch_fleet_history_days.dart';
import 'package:client/src/features/geofences/domain/use_cases/manage_fleet_geofences.dart';
import 'package:client/src/features/tracking/domain/use_cases/observe_tracker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:client/src/features/fleet/presentation/cubit/fleet_map_cubit.dart';

class _FakeFleetRepositories
    implements DevicesRepository, HistoryRepository, GeofencesRepository {
  _FakeFleetRepositories(
    this.fetch, {
    this.history = const [],
    this.historyDays = const [],
    this.geofences = const [],
    this.geofenceEvents = const [],
  });

  final Future<Either<Failure, List<FleetDevice>>> Function() fetch;
  final List<FleetHistoryPoint> history;
  final List<DateTime> historyDays;
  final List<FleetGeofence> geofences;
  final List<GeofenceEvent> geofenceEvents;
  int historyRequests = 0;
  DateTime? requestedHistoryFrom;
  DateTime? requestedHistoryTo;

  @override
  Future<Either<Failure, void>> addSimulatedDevice({
    required String deviceId,
    required String name,
    required String imei,
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) async => const Right(null);

  @override
  Future<Either<Failure, List<FleetDevice>>> fetchDevices() => fetch();

  @override
  Future<Either<Failure, List<DateTime>>> fetchHistoryDays(
    String deviceId,
  ) async => Right(historyDays);

  @override
  Future<Either<Failure, List<FleetHistoryPoint>>> fetchHistory(
    String deviceId, {
    required DateTime from,
    required DateTime to,
    int limit = 1000,
  }) async {
    historyRequests++;
    requestedHistoryFrom = from;
    requestedHistoryTo = to;
    return Right(history);
  }

  @override
  Future<Either<Failure, List<FleetGeofence>>> fetchGeofences() async =>
      Right(geofences);

  @override
  Future<Either<Failure, FleetGeofence>> createGeofence(
    FleetGeofence geofence,
  ) async => Right(
    FleetGeofence(
      id: 'created-zone',
      name: geofence.name,
      shape: geofence.shape,
      center: geofence.center,
      radiusMeters: geofence.radiusMeters,
      vertices: geofence.vertices,
      deviceIds: geofence.deviceIds,
      active: geofence.active,
    ),
  );

  @override
  Future<Either<Failure, FleetGeofence>> updateGeofence(
    String geofenceId, {
    String? name,
    bool? active,
  }) async => Right(
    FleetGeofence(
      id: geofenceId,
      name: name ?? 'Zone',
      shape: GeofenceShape.circle,
      center: const GeoPoint(latitude: 30, longitude: 31),
      radiusMeters: 100,
      active: active ?? true,
    ),
  );

  @override
  Future<Either<Failure, FleetGeofence>> assignGeofenceDevices(
    String geofenceId,
    List<String> deviceIds,
  ) async => Right(
    FleetGeofence(
      id: geofenceId,
      name: 'Zone',
      shape: GeofenceShape.circle,
      center: const GeoPoint(latitude: 30, longitude: 31),
      radiusMeters: 100,
      deviceIds: deviceIds,
    ),
  );

  @override
  Future<Either<Failure, void>> deleteGeofence(String geofenceId) async =>
      const Right(null);

  @override
  Future<Either<Failure, List<GeofenceEvent>>> fetchGeofenceEvents({
    required String deviceId,
    required DateTime from,
    required DateTime to,
  }) async => Right(geofenceEvents);
}

class _FakeTelemetryRepository implements TelemetryRepository {
  @override
  void connect({
    required void Function(TelemetryUpdate update) onTelemetry,
    required void Function(GeofenceEvent event) onGeofenceAlert,
    required void Function(TrackerConnectionStatus status) onConnectionStatus,
    required void Function(Failure failure) onFailure,
  }) {}

  @override
  Future<void> dispose() async {}
}

class _FakeSocketService implements SocketService {
  @override
  SocketState get state => const SocketState(status: SocketStatus.connected);

  @override
  Stream<SocketState> get stream => const Stream.empty();

  @override
  SocketEventSubscription onEvent(
    String event,
    void Function(dynamic data) handler,
  ) => _FakeSocketEventSubscription();

  @override
  void emitEvent(String event, [dynamic data]) {}
}

class _FakeSocketEventSubscription implements SocketEventSubscription {
  @override
  void cancel() {}
}

FleetMapCubit _cubit(_FakeFleetRepositories repository) => FleetMapCubit(
  FetchFleetDevices(repository),
  FetchFleetHistory(repository),
  FetchFleetHistoryDays(repository),
  ObserveTracker(_FakeTelemetryRepository()),
  ManageFleetGeofences(repository),
  AddSimulatedDevice(repository),
);

Widget _fleetMap(_FakeFleetRepositories repository) => BlocProvider(
  create: (_) => _cubit(repository)..initialize(),
  child: FleetMapPage(
    socketUrl: 'http://localhost:3000',
    socketCubit: _FakeSocketService(),
    chatDataSource: ChatRemoteDataSource(dio: Dio()),
    loadUsers: () async => [],
    createUser: ({required email, required password}) async => AdminUserModel(
      id: 'user-id',
      email: email,
      role: 'user',
      createdAt: DateTime.utc(2026, 12, 3),
    ),
  ),
);

Future<void> _openDevices(WidgetTester tester) async {
  await tester.tap(find.text('Devices'));
  await tester.pumpAndSettle();
}

Future<void> _openLiveMap(WidgetTester tester) async {
  await tester.tap(find.text('Live map'));
  await tester.pumpAndSettle();
}

FleetDevice _device() => FleetDevice(
  id: 'TRK-0001',
  name: 'Truck 01',
  position: const GeoPoint(latitude: 30.0444, longitude: 31.2357),
  lastSeenAt: DateTime.parse('2026-11-05T09:15:02Z'),
);

FleetDevice _secondDevice() => FleetDevice(
  id: 'TRK-0002',
  name: 'Van 02',
  position: const GeoPoint(latitude: 30.1, longitude: 31.3),
  lastSeenAt: DateTime.parse('2026-11-05T09:15:02Z'),
);

void main() {
  testWidgets('shows loading state and then devices from the API', (
    tester,
  ) async {
    final response = Completer<Either<Failure, List<FleetDevice>>>();
    await tester.pumpWidget(
      MaterialApp(
        home: _fleetMap(_FakeFleetRepositories(() => response.future)),
      ),
    );

    expect(find.text('FLEET LIVE'), findsOneWidget);
    await tester.tap(find.text('Devices'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Loading devices...'), findsWidgets);

    response.complete(Right([_device()]));
    await tester.pumpAndSettle();

    expect(find.text('Truck 01'), findsOneWidget);
    expect(find.textContaining('TRK-0001'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('shows the desktop workspace navigation on wide screens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(
      MaterialApp(
        home: _fleetMap(_FakeFleetRepositories(() async => Right([_device()]))),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('WORKSPACE'), findsOneWidget);
    expect(find.text('Live map'), findsOneWidget);
    expect(find.text('Playback'), findsOneWidget);
    expect(find.text('Devices'), findsOneWidget);
    expect(find.text('Users'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('opens the Users workspace from mobile navigation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 800);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(
      MaterialApp(
        home: _fleetMap(_FakeFleetRepositories(() async => Right([_device()]))),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.tap(find.text('Devices'));
    await tester.pumpAndSettle();
    expect(
      find.text('Fleet devices and their latest telemetry.'),
      findsOneWidget,
    );
    expect(find.textContaining('TRK-0001'), findsOneWidget);
    expect(find.text('Add device'), findsOneWidget);
    await tester.tap(find.text('Add device'));
    await tester.pumpAndSettle();
    expect(find.text('Add simulated vehicle'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Users'));
    await tester.pumpAndSettle();

    expect(find.text('Accounts and roles from the backend.'), findsOneWidget);
    expect(find.text('No users found.'), findsOneWidget);

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('shows a retry action when device loading fails', (tester) async {
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: _fleetMap(
          _FakeFleetRepositories(() async {
            attempts++;
            if (attempts == 1) {
              return const Left(UnknownFailure('service unavailable'));
            }
            return Right([_device()]);
          }),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _openDevices(tester);
    expect(find.textContaining('service unavailable'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.text('Truck 01'), findsOneWidget);
    expect(find.textContaining('service unavailable'), findsNothing);
  });

  testWidgets('search filters vehicles and map markers by name or ID', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: _fleetMap(
          _FakeFleetRepositories(
            () async => Right([_device(), _secondDevice()]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _openDevices(tester);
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
        home: _fleetMap(_FakeFleetRepositories(() async => Right([_device()]))),
      ),
    );
    await tester.pumpAndSettle();

    await _openDevices(tester);
    await tester.tap(find.text('Truck 01'));
    await tester.pumpAndSettle();
    await _openLiveMap(tester);
    expect(find.text('Stop following'), findsOneWidget);

    await tester.tap(find.text('Stop following'));
    await tester.pumpAndSettle();
    expect(find.text('Stop following'), findsNothing);
  });

  testWidgets('history playback moves along its timeline then returns live', (
    tester,
  ) async {
    final repository = _FakeFleetRepositories(
      () async => Right([_device()]),
      historyDays: [DateTime.utc(2026, 11, 11), DateTime.utc(2026, 11, 10)],
      history: [
        FleetHistoryPoint(
          latitude: 30.04,
          longitude: 31.23,
          recordedAt: DateTime.utc(2026, 11, 10, 1),
        ),
        FleetHistoryPoint(
          latitude: 30.05,
          longitude: 31.24,
          recordedAt: DateTime.utc(2026, 11, 10, 23),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp(home: _fleetMap(repository)));
    await tester.pumpAndSettle();

    await _openDevices(tester);
    await tester.tap(find.text('Truck 01'));
    await tester.pumpAndSettle();
    await _openLiveMap(tester);

    expect(find.text('2026-11-11'), findsOneWidget);
    expect(find.byTooltip('Play selected day'), findsOneWidget);
    expect(repository.historyRequests, 0);
    expect(tester.widget<GoogleMap>(find.byType(GoogleMap)).polylines, isEmpty);

    final dayDropdown = tester.widget<DropdownButton<DateTime>>(
      find.byType(DropdownButton<DateTime>),
    );
    dayDropdown.onChanged!(DateTime.utc(2026, 11, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Play selected day'));
    await tester.pump();

    final map = tester.widget<GoogleMap>(find.byType(GoogleMap));
    expect(repository.historyRequests, 1);
    expect(repository.requestedHistoryFrom, DateTime.utc(2026, 11, 10));
    expect(
      repository.requestedHistoryTo,
      DateTime.utc(2026, 11, 10, 23, 59, 59, 999),
    );
    expect(map.polylines.single.points, const [
      LatLng(30.04, 31.23),
      LatLng(30.05, 31.24),
    ]);
    expect(map.markers.map((marker) => marker.markerId.value), [
      'history-playback-position',
    ]);
    expect(find.text('Vehicles'), findsNothing);
    expect(find.byType(Slider), findsOneWidget);

    var slider = tester.widget<Slider>(find.byType(Slider));
    slider.onChangeStart?.call(slider.value);
    slider.onChanged!(0.5);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final transitioningMarker = tester
        .widget<GoogleMap>(find.byType(GoogleMap))
        .markers
        .single;
    expect(transitioningMarker.position, const LatLng(30.0425, 31.2325));
    await tester.pump(const Duration(milliseconds: 50));
    final halfwayMarker = tester
        .widget<GoogleMap>(find.byType(GoogleMap))
        .markers
        .single;
    expect(halfwayMarker.position, const LatLng(30.045, 31.235));

    slider = tester.widget<Slider>(find.byType(Slider));
    slider.onChanged!(1);
    slider.onChangeEnd!(1);
    await tester.pumpAndSettle();

    final cubit = BlocProvider.of<FleetMapCubit>(
      tester.element(find.byType(FleetMapPage)),
    );
    expect(cubit.state.historyPlaybackDeviceId, isNull);
    expect(cubit.state.historyPoints, isEmpty);
    final liveMap = tester.widget<GoogleMap>(find.byType(GoogleMap));
    expect(liveMap.polylines, isEmpty);
    expect(liveMap.markers.map((marker) => marker.markerId.value), [
      'TRK-0001',
    ]);
    expect(find.byType(Slider), findsNothing);
    expect(find.byTooltip('Play selected day'), findsOneWidget);
  });

  testWidgets('playback speed changes timeline advancement', (tester) async {
    final repository = _FakeFleetRepositories(
      () async => Right([_device()]),
      historyDays: [DateTime.utc(2026, 11, 10)],
      history: [
        FleetHistoryPoint(
          latitude: 30.04,
          longitude: 31.23,
          recordedAt: DateTime.utc(2026, 11, 10),
        ),
        FleetHistoryPoint(
          latitude: 30.05,
          longitude: 31.24,
          recordedAt: DateTime.utc(2026, 11, 10, 0, 1),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp(home: _fleetMap(repository)));
    await tester.pumpAndSettle();
    await _openDevices(tester);
    await tester.tap(find.text('Truck 01'));
    await tester.pumpAndSettle();
    await _openLiveMap(tester);
    await tester.tap(find.byTooltip('Play selected day'));
    await tester.pump();

    final speedMenu = tester.widget<PopupMenuButton<double>>(
      find.byType(PopupMenuButton<double>),
    );
    expect(
      speedMenu
          .itemBuilder(tester.element(find.byType(PopupMenuButton<double>)))
          .map((item) => (item as PopupMenuItem<double>).value),
      contains(4.0),
    );
    final initialProgress = tester.widget<Slider>(find.byType(Slider)).value;
    for (var tick = 0; tick < 5; tick++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final normalProgress = tester.widget<Slider>(find.byType(Slider)).value;
    speedMenu.onSelected!(4);
    await tester.pump();
    final cubit = BlocProvider.of<FleetMapCubit>(
      tester.element(find.byType(FleetMapPage)),
    );
    expect(cubit.state.historyPlaybackSpeed, 4);
    for (var tick = 0; tick < 5; tick++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    final fasterProgress = tester.widget<Slider>(find.byType(Slider)).value;
    expect(
      fasterProgress - normalProgress,
      closeTo((normalProgress - initialProgress) * 4, 0.0002),
    );
  });

  testWidgets('playback workspace selects a vehicle and starts its history', (
    tester,
  ) async {
    final repository = _FakeFleetRepositories(
      () async => Right([_device()]),
      historyDays: [DateTime.utc(2026, 11, 10)],
      history: [
        FleetHistoryPoint(
          latitude: 30.04,
          longitude: 31.23,
          recordedAt: DateTime.utc(2026, 11, 10),
        ),
        FleetHistoryPoint(
          latitude: 30.05,
          longitude: 31.24,
          recordedAt: DateTime.utc(2026, 11, 10, 0, 1),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp(home: _fleetMap(repository)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Playback'));
    await tester.pumpAndSettle();
    expect(find.text('Review a vehicle route history'), findsOneWidget);

    await tester.tap(find.text('Truck 01'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Play selected day'), findsOneWidget);
    await tester.tap(find.byTooltip('Play selected day'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(repository.historyRequests, 1);
    expect(find.byType(Slider), findsOneWidget);
  });

  testWidgets('history playback returns to live tracking when it finishes', (
    tester,
  ) async {
    final repository = _FakeFleetRepositories(
      () async => Right([_device()]),
      historyDays: [DateTime.utc(2026, 11, 10)],
      history: const [
        FleetHistoryPoint(latitude: 30.04, longitude: 31.23),
        FleetHistoryPoint(latitude: 30.05, longitude: 31.24),
      ],
    );
    await tester.pumpWidget(MaterialApp(home: _fleetMap(repository)));
    await tester.pumpAndSettle();
    await _openDevices(tester);
    await tester.tap(find.text('Truck 01'));
    await tester.pumpAndSettle();
    await _openLiveMap(tester);
    await tester.tap(find.byTooltip('Play selected day'));
    await tester.pump();

    var slider = tester.widget<Slider>(find.byType(Slider));
    slider.onChangeStart?.call(slider.value);
    slider.onChanged!(0.9995);
    slider.onChangeEnd!(0.9995);
    for (var tick = 0; tick < 10; tick++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();

    final map = tester.widget<GoogleMap>(find.byType(GoogleMap));
    expect(map.polylines, isEmpty);
    expect(map.markers.map((marker) => marker.markerId.value), ['TRK-0001']);
    expect(find.byTooltip('Play selected day'), findsOneWidget);
  });

  testWidgets('shows geofence overlays and exposes zone management actions', (
    tester,
  ) async {
    final circle = FleetGeofence(
      id: 'circle-1',
      name: 'Depot',
      shape: GeofenceShape.circle,
      center: const GeoPoint(latitude: 30, longitude: 31),
      radiusMeters: 500,
    );
    final polygon = FleetGeofence(
      id: 'polygon-1',
      name: 'Yard',
      shape: GeofenceShape.polygon,
      vertices: const [
        GeoPoint(latitude: 30, longitude: 31),
        GeoPoint(latitude: 30, longitude: 32),
        GeoPoint(latitude: 31, longitude: 32),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: _fleetMap(
          _FakeFleetRepositories(
            () async => Right([_device()]),
            geofences: [circle, polygon],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final map = tester.widget<GoogleMap>(find.byType(GoogleMap));
    expect(map.circles.single.circleId.value, 'geofence-circle-1');
    expect(map.polygons.single.polygonId.value, 'geofence-polygon-1');

    await tester.tap(find.byTooltip('Manage geofences'));
    await tester.pumpAndSettle();
    expect(find.text('Geofences'), findsNWidgets(2));
    expect(find.text('Depot'), findsOneWidget);
    expect(find.text('Yard'), findsOneWidget);
    expect(find.text('Draw circle'), findsOneWidget);
    expect(find.text('Draw polygon'), findsOneWidget);
  });

  testWidgets('places a circle geofence after selecting a map point', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: _fleetMap(_FakeFleetRepositories(() async => Right([_device()]))),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Manage geofences'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Draw circle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'New depot');
    await tester.enterText(find.byType(TextFormField).at(1), '350');
    await tester.tap(find.text('Place on map'));
    await tester.pumpAndSettle();
    expect(find.text('Tap map to place circle'), findsOneWidget);

    tester.widget<GoogleMap>(find.byType(GoogleMap)).onTap!(
      const LatLng(30.2, 31.4),
    );
    await tester.pumpAndSettle();

    final map = tester.widget<GoogleMap>(find.byType(GoogleMap));
    expect(map.circles, hasLength(1));
    expect(map.circles.single.center, const LatLng(30.2, 31.4));
    expect(map.circles.single.radius, 350);
  });

  testWidgets('shows geofence transitions as markers during playback', (
    tester,
  ) async {
    final event = GeofenceEvent(
      id: 'event-1',
      deviceId: 'TRK-0001',
      geofenceId: 'zone-1',
      geofenceName: 'Depot',
      transition: GeofenceTransition.enter,
      position: const GeoPoint(latitude: 30.045, longitude: 31.235),
      occurredAt: DateTime.utc(2026, 11, 10, 12),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: _fleetMap(
          _FakeFleetRepositories(
            () async => Right([_device()]),
            historyDays: [DateTime.utc(2026, 11, 10)],
            history: [
              FleetHistoryPoint(
                latitude: 30.04,
                longitude: 31.23,
                recordedAt: DateTime.utc(2026, 11, 10, 1),
              ),
              FleetHistoryPoint(
                latitude: 30.05,
                longitude: 31.24,
                recordedAt: DateTime.utc(2026, 11, 10, 23),
              ),
            ],
            geofenceEvents: [event],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openDevices(tester);
    await tester.tap(find.text('Truck 01'));
    await tester.pumpAndSettle();
    await _openLiveMap(tester);
    await tester.tap(find.byTooltip('Play selected day'));
    await tester.pump();
    await tester.pump();

    final eventMarker = tester
        .widget<GoogleMap>(find.byType(GoogleMap))
        .markers
        .singleWhere(
          (marker) => marker.markerId.value == 'geofence-event-event-1',
        );
    expect(eventMarker.position, const LatLng(30.045, 31.235));
    expect(eventMarker.infoWindow.title, 'Entered Depot');
  });
}
