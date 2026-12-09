import 'package:either_dart/either.dart';
import 'package:client/src/core/errors/failure.dart';
import 'package:client/src/features/devices/domain/entities/fleet_device.dart';
import 'package:client/src/features/geofences/domain/entities/fleet_geofence.dart';
import 'package:client/src/features/history/domain/entities/fleet_history_point.dart';
import 'package:client/src/core/domain/entities/geo_point.dart';
import 'package:client/src/features/geofences/domain/entities/geofence_event.dart';
import 'package:client/src/features/tracking/domain/entities/telemetry_update.dart';
import 'package:client/src/features/tracking/domain/entities/tracker_connection_status.dart';
import 'package:client/src/features/tracking/domain/entities/vehicle_telemetry.dart';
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
import 'package:client/src/features/fleet/presentation/cubit/fleet_map_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeFleetRepositories
    implements DevicesRepository, HistoryRepository, GeofencesRepository {
  _FakeFleetRepositories({
    this.devices = const [],
    this.historyDays = const [],
    this.historyPoints = const [],
    this.geofenceEvents = const [],
    this.geofences = const [],
    this.geofenceMutationFailure,
  });

  final List<FleetDevice> devices;
  final List<DateTime> historyDays;
  final List<FleetHistoryPoint> historyPoints;
  final List<GeofenceEvent> geofenceEvents;
  final List<FleetGeofence> geofences;
  final Failure? geofenceMutationFailure;
  Map<String, Object?>? simulatedDeviceArguments;

  @override
  Future<Either<Failure, void>> addSimulatedDevice({
    required String deviceId,
    required String name,
    required String imei,
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) async {
    simulatedDeviceArguments = {
      'deviceId': deviceId,
      'name': name,
      'imei': imei,
      'startLat': startLat,
      'startLng': startLng,
      'endLat': endLat,
      'endLng': endLng,
    };
    return const Right(null);
  }

  @override
  Future<Either<Failure, List<FleetDevice>>> fetchDevices() async =>
      Right(devices);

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
  }) async => Right(historyPoints);

  @override
  Future<Either<Failure, List<FleetGeofence>>> fetchGeofences() async =>
      Right(geofences);

  @override
  Future<Either<Failure, FleetGeofence>> createGeofence(
    FleetGeofence geofence,
  ) async {
    final failure = geofenceMutationFailure;
    if (failure != null) return Left(failure);
    return Right(
      FleetGeofence(
        id: 'zone-1',
        name: geofence.name,
        shape: geofence.shape,
        center: geofence.center,
        radiusMeters: geofence.radiusMeters,
        vertices: geofence.vertices,
        deviceIds: geofence.deviceIds,
        active: geofence.active,
      ),
    );
  }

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

class _TelemetryRepository implements TelemetryRepository {
  void Function(TelemetryUpdate update)? _onTelemetry;
  void Function(GeofenceEvent event)? _onGeofenceAlert;
  void Function(Failure failure)? _onFailure;
  bool disposed = false;

  @override
  void connect({
    required void Function(TelemetryUpdate update) onTelemetry,
    required void Function(GeofenceEvent event) onGeofenceAlert,
    required void Function(TrackerConnectionStatus status) onConnectionStatus,
    required void Function(Failure failure) onFailure,
  }) {
    _onTelemetry = onTelemetry;
    _onGeofenceAlert = onGeofenceAlert;
    _onFailure = onFailure;
  }

  void emitTelemetry(TelemetryUpdate update) => _onTelemetry?.call(update);

  void emitGeofenceAlert(GeofenceEvent event) => _onGeofenceAlert?.call(event);

  void emitFailure(Failure failure) => _onFailure?.call(failure);

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}

FleetMapCubit _createCubit(
  _FakeFleetRepositories fleetRepository,
  TelemetryRepository telemetryRepository,
) => FleetMapCubit(
  FetchFleetDevices(fleetRepository),
  FetchFleetHistory(fleetRepository),
  FetchFleetHistoryDays(fleetRepository),
  ObserveTracker(telemetryRepository),
  ManageFleetGeofences(fleetRepository),
  AddSimulatedDevice(fleetRepository),
);

FleetDevice _device() => FleetDevice(
  id: 'TRK-1',
  name: 'Truck 1',
  position: const GeoPoint(latitude: 30, longitude: 31),
  lastSeenAt: DateTime.utc(2026),
);

GeofenceEvent _event() => GeofenceEvent(
  id: 'event-1',
  deviceId: 'TRK-1',
  geofenceId: 'zone-1',
  geofenceName: 'Depot',
  transition: GeofenceTransition.enter,
  position: const GeoPoint(latitude: 30, longitude: 31),
  occurredAt: DateTime.utc(2026, 11, 10, 9),
);

void main() {
  test('loads devices into immutable state', () async {
    final cubit = _createCubit(
      _FakeFleetRepositories(devices: [_device()]),
      _TelemetryRepository(),
    );

    await cubit.loadDevices(initial: true);

    expect(cubit.state.isLoadingDevices, isFalse);
    expect(cubit.state.vehicles['TRK-1']?.name, 'Truck 1');
    expect(
      () => cubit.state.vehicles['TRK-2'] = const VehicleTelemetry(
        deviceId: 'TRK-2',
        position: GeoPoint(latitude: 30, longitude: 31),
      ),
      throwsUnsupportedError,
    );
    await cubit.close();
  });

  test('adds a simulated device through the domain use case', () async {
    final repository = _FakeFleetRepositories();
    final cubit = _createCubit(repository, _TelemetryRepository());

    await cubit.addSimulatedDevice(
      deviceId: 'TRK-2',
      name: 'Truck 2',
      imei: '123456789012345',
      startLat: 30,
      startLng: 31,
      endLat: 32,
      endLng: 33,
    );

    expect(repository.simulatedDeviceArguments, {
      'deviceId': 'TRK-2',
      'name': 'Truck 2',
      'imei': '123456789012345',
      'startLat': 30.0,
      'startLng': 31.0,
      'endLat': 32.0,
      'endLng': 33.0,
    });
    await cubit.close();
  });

  test('preserves geofence mutation failures as Either results', () async {
    final cubit = _createCubit(
      _FakeFleetRepositories(
        geofenceMutationFailure: const ServerFailure('Unable to create zone.'),
      ),
      _TelemetryRepository(),
    );

    final result = await cubit.createGeofence(
      FleetGeofence(
        name: 'Depot',
        shape: GeofenceShape.circle,
        center: const GeoPoint(latitude: 30, longitude: 31),
        radiusMeters: 100,
      ),
    );

    expect(result.isLeft, isTrue);
    expect(result.left.message, 'Unable to create zone.');
    expect(cubit.state.geofenceError, 'Unable to create zone.');
    expect(cubit.state.isSavingGeofence, isFalse);
    await cubit.close();
  });

  test(
    'loads available days when focusing and selects the newest day',
    () async {
      final newestDay = DateTime.utc(2026, 11, 10);
      final cubit = _createCubit(
        _FakeFleetRepositories(
          devices: [_device()],
          historyDays: [newestDay, DateTime.utc(2026, 11, 8)],
        ),
        _TelemetryRepository(),
      );
      await cubit.loadDevices(initial: true);

      await cubit.focusVehicle(cubit.state.vehicles['TRK-1']!);

      expect(cubit.state.historyDays, [newestDay, DateTime.utc(2026, 11, 8)]);
      expect(cubit.state.selectedHistoryDay, newestDay);
      expect(cubit.state.isLoadingHistoryDays, isFalse);
      await cubit.close();
    },
  );

  test(
    'applies telemetry only to accessible devices and disposes its socket',
    () async {
      final telemetryRepository = _TelemetryRepository();
      final cubit = _createCubit(
        _FakeFleetRepositories(devices: [_device()]),
        telemetryRepository,
      );
      cubit.initialize();
      await cubit.loadDevices(initial: true);
      telemetryRepository.emitTelemetry(
        const TelemetryUpdate(
          deviceId: 'TRK-1',
          position: GeoPoint(latitude: 31, longitude: 32),
          speed: 48,
          heading: 90,
          ignition: true,
          battery: 88,
          recordedAt: null,
        ),
      );
      telemetryRepository.emitTelemetry(
        const TelemetryUpdate(
          deviceId: 'TRK-2',
          position: GeoPoint(latitude: 31, longitude: 32),
          speed: 48,
          heading: 90,
          ignition: true,
          battery: 88,
          recordedAt: null,
        ),
      );

      expect(cubit.state.vehicles['TRK-1']?.speed, 48);
      expect(cubit.state.vehicles.containsKey('TRK-2'), isFalse);
      expect(cubit.state.lastTelemetryDeviceId, 'TRK-1');
      await cubit.close();
      expect(telemetryRepository.disposed, isTrue);
    },
  );

  test('removes devices no longer returned by the access list', () async {
    final devices = [_device()];
    final cubit = _createCubit(
      _FakeFleetRepositories(devices: devices),
      _TelemetryRepository(),
    );

    await cubit.loadDevices(initial: true);
    expect(cubit.state.vehicles.keys, contains('TRK-1'));

    devices.clear();
    await cubit.loadDevices();

    expect(cubit.state.vehicles, isEmpty);
    await cubit.close();
  });

  test('surfaces typed failures from the socket callback', () async {
    final telemetryRepository = _TelemetryRepository();
    final cubit = _createCubit(_FakeFleetRepositories(), telemetryRepository);
    cubit.initialize();
    telemetryRepository.emitFailure(
      const ParsingFailure('Telemetry update has an invalid format.'),
    );

    expect(cubit.state.socketError, 'Telemetry update has an invalid format.');
    await cubit.close();
  });

  test(
    'stores socket geofence alerts and loads playback event markers',
    () async {
      final event = _event();
      final telemetryRepository = _TelemetryRepository();
      final cubit = _createCubit(
        _FakeFleetRepositories(
          devices: [_device()],
          historyPoints: const [FleetHistoryPoint(latitude: 30, longitude: 31)],
          geofenceEvents: [event],
          geofences: [
            FleetGeofence(
              id: 'zone-1',
              name: 'Depot',
              shape: GeofenceShape.circle,
              center: const GeoPoint(latitude: 30, longitude: 31),
              radiusMeters: 100,
            ),
          ],
        ),
        telemetryRepository,
      );
      cubit.initialize();
      telemetryRepository.emitGeofenceAlert(event);
      expect(cubit.state.recentGeofenceAlerts, [event]);

      await cubit.loadDevices(initial: true);
      await cubit.loadHistory(
        cubit.state.vehicles['TRK-1']!,
        day: DateTime.utc(2026, 11, 10),
      );
      expect(cubit.state.geofenceEvents, [event]);
      expect(cubit.state.geofences.single.name, 'Depot');
      await cubit.close();
    },
  );
}
