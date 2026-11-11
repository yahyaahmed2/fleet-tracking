import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/fleet_device.dart';
import '../../domain/entities/telemetry_update.dart';
import '../../domain/entities/tracker_connection_status.dart';
import '../../domain/entities/vehicle_telemetry.dart';
import '../../domain/use_cases/fetch_fleet_devices.dart';
import '../../domain/use_cases/fetch_fleet_history.dart';
import '../../domain/use_cases/observe_tracker.dart';
import 'fleet_map_state.dart';

class FleetMapCubit extends Cubit<FleetMapState> {
  FleetMapCubit(this._fetchDevices, this._fetchHistory, this._observeTracker)
    : super(FleetMapState());

  final FetchFleetDevices _fetchDevices;
  final FetchFleetHistory _fetchHistory;
  final ObserveTracker _observeTracker;
  StreamSubscription<TelemetryUpdate>? _telemetrySubscription;
  StreamSubscription<TrackerConnectionStatus>? _statusSubscription;
  bool _initialized = false;

  void initialize() {
    if (_initialized || isClosed) return;
    _initialized = true;
    _statusSubscription = _observeTracker.connectionStatuses.listen((status) {
      if (!isClosed) emit(state.copyWith(connectionStatus: status));
    });
    _telemetrySubscription = _observeTracker.telemetryUpdates.listen(
      _onTelemetry,
    );
    _observeTracker.connect();
    unawaited(loadDevices(initial: true));
  }

  Future<void> loadDevices({bool initial = false}) async {
    if (isClosed) return;
    if (!initial) {
      emit(state.copyWith(isLoadingDevices: true, clearDeviceLoadError: true));
    }
    try {
      final devices = await _fetchDevices();
      if (isClosed) return;
      final vehicles = Map<String, VehicleTelemetry>.of(state.vehicles);
      for (final device in devices) {
        vehicles.putIfAbsent(device.id, () => _fromDevice(device));
      }
      emit(
        state.copyWith(
          vehicles: vehicles,
          isLoadingDevices: false,
          clearDeviceLoadError: true,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(
        state.copyWith(
          isLoadingDevices: false,
          deviceLoadError:
              'Unable to load devices. Check the tracker service and retry.',
        ),
      );
    }
  }

  void setSearchQuery(String query) {
    if (isClosed) return;
    emit(state.copyWith(searchQuery: query));
  }

  Future<void> focusVehicle(VehicleTelemetry vehicle) async {
    if (isClosed) return;
    emit(
      state.copyWith(
        selectedDeviceId: vehicle.deviceId,
        followDeviceId: vehicle.deviceId,
      ),
    );
    await loadHistory(vehicle);
  }

  Future<void> loadHistory(VehicleTelemetry vehicle) async {
    if (isClosed) return;
    final deviceId = vehicle.deviceId;
    emit(state.copyWith(selectedDeviceId: deviceId, historyPoints: const []));
    final to = DateTime.now();
    try {
      final points = await _fetchHistory(
        deviceId,
        from: to.subtract(const Duration(hours: 24)),
        to: to,
      );
      if (isClosed || state.selectedDeviceId != deviceId) return;
      emit(state.copyWith(historyPoints: points));
    } catch (_) {
      if (isClosed || state.selectedDeviceId != deviceId) return;
      emit(state.copyWith(historyPoints: const []));
    }
  }

  void stopFollowing() {
    if (isClosed) return;
    emit(state.copyWith(clearFollowDeviceId: true));
  }

  void _onTelemetry(TelemetryUpdate update) {
    if (isClosed) return;
    final vehicles = Map<String, VehicleTelemetry>.of(state.vehicles);
    vehicles[update.deviceId] = VehicleTelemetry(
      deviceId: update.deviceId,
      name: vehicles[update.deviceId]?.name,
      position: update.position,
      speed: update.speed,
      heading: update.heading,
      ignition: update.ignition,
      battery: update.battery,
      lastSeenAt: update.recordedAt,
    );
    emit(
      state.copyWith(
        vehicles: vehicles,
        lastUpdate: DateTime.now(),
        telemetryRevision: state.telemetryRevision + 1,
        lastTelemetryDeviceId: update.deviceId,
      ),
    );
  }

  VehicleTelemetry _fromDevice(FleetDevice device) => VehicleTelemetry(
    deviceId: device.id,
    name: device.name,
    position: device.position,
    lastSeenAt: device.lastSeenAt,
  );

  @override
  Future<void> close() async {
    await _telemetrySubscription?.cancel();
    await _statusSubscription?.cancel();
    await _observeTracker.dispose();
    await super.close();
  }
}
