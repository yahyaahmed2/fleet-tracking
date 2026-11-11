import 'dart:async';

import 'package:client/src/features/fleet/domain/entities/fleet_device.dart';
import 'package:client/src/features/fleet/domain/entities/fleet_history_point.dart';
import 'package:client/src/features/fleet/domain/entities/geo_point.dart';
import 'package:client/src/features/fleet/domain/entities/telemetry_update.dart';
import 'package:client/src/features/fleet/domain/entities/tracker_connection_status.dart';
import 'package:client/src/features/fleet/domain/entities/vehicle_telemetry.dart';
import 'package:client/src/features/fleet/domain/repositories/fleet_repository.dart';
import 'package:client/src/features/fleet/domain/repositories/telemetry_repository.dart';
import 'package:client/src/features/fleet/domain/use_cases/fetch_fleet_devices.dart';
import 'package:client/src/features/fleet/domain/use_cases/fetch_fleet_history.dart';
import 'package:client/src/features/fleet/domain/use_cases/fetch_fleet_history_days.dart';
import 'package:client/src/features/fleet/domain/use_cases/observe_tracker.dart';
import 'package:client/src/features/fleet/presentation/cubit/fleet_map_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

class _FleetRepository implements FleetRepository {
  _FleetRepository({this.devices = const [], this.historyDays = const []});

  final List<FleetDevice> devices;
  final List<DateTime> historyDays;

  @override
  Future<List<FleetDevice>> fetchDevices() async => devices;

  @override
  Future<List<DateTime>> fetchHistoryDays(String deviceId) async => historyDays;

  @override
  Future<List<FleetHistoryPoint>> fetchHistory(
    String deviceId, {
    required DateTime from,
    required DateTime to,
    int limit = 1000,
  }) async => [];
}

class _TelemetryRepository implements TelemetryRepository {
  final _telemetry = StreamController<TelemetryUpdate>.broadcast();
  final _statuses = StreamController<TrackerConnectionStatus>.broadcast();
  bool disposed = false;

  @override
  Stream<TelemetryUpdate> get telemetryUpdates => _telemetry.stream;

  @override
  Stream<TrackerConnectionStatus> get connectionStatuses => _statuses.stream;

  @override
  void connect() {}

  @override
  Future<void> dispose() async {
    disposed = true;
    await _telemetry.close();
    await _statuses.close();
  }
}

FleetMapCubit _createCubit(
  FleetRepository fleetRepository,
  TelemetryRepository telemetryRepository,
) => FleetMapCubit(
  FetchFleetDevices(fleetRepository),
  FetchFleetHistory(fleetRepository),
  FetchFleetHistoryDays(fleetRepository),
  ObserveTracker(telemetryRepository),
);

FleetDevice _device() => FleetDevice(
  id: 'TRK-1',
  name: 'Truck 1',
  position: const GeoPoint(latitude: 30, longitude: 31),
  lastSeenAt: DateTime.utc(2026),
);

void main() {
  test('loads devices into immutable state', () async {
    final cubit = _createCubit(
      _FleetRepository(devices: [_device()]),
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

  test(
    'loads available days when focusing and selects the newest day',
    () async {
      final newestDay = DateTime.utc(2026, 11, 10);
      final cubit = _createCubit(
        _FleetRepository(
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

  test('applies live telemetry and disposes its subscription', () async {
    final telemetryRepository = _TelemetryRepository();
    final cubit = _createCubit(_FleetRepository(), telemetryRepository);
    cubit.initialize();
    final updatedState = cubit.stream.firstWhere(
      (state) => state.telemetryRevision == 1,
    );
    telemetryRepository._telemetry.add(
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

    final state = await updatedState.timeout(const Duration(seconds: 1));

    expect(state.vehicles['TRK-2']?.speed, 48);
    expect(state.lastTelemetryDeviceId, 'TRK-2');
    await cubit.close();
    expect(telemetryRepository.disposed, isTrue);
  });
}
