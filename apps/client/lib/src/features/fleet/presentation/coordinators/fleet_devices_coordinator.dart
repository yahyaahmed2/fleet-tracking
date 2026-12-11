import 'dart:async';

import 'package:client/src/features/devices/domain/entities/fleet_device.dart';
import 'package:client/src/features/geofences/domain/entities/geofence_event.dart';
import 'package:client/src/features/tracking/domain/entities/telemetry_update.dart';
import 'package:client/src/features/tracking/domain/entities/tracker_connection_status.dart';
import 'package:client/src/features/tracking/domain/entities/vehicle_telemetry.dart';
import 'package:client/src/features/devices/domain/use_cases/fetch_fleet_devices.dart';
import 'package:client/src/features/tracking/domain/use_cases/observe_tracker.dart';
import 'package:client/src/features/fleet/presentation/cubit/fleet_map_state.dart';

/// Owns live device loading, search, and tracker socket state.
class FleetDevicesCoordinator {
  FleetDevicesCoordinator(
    this._readState,
    this._emitState,
    this._isClosed,
    this._fetchDevices,
    this._observeTracker,
  );

  final FleetMapState Function() _readState;
  final void Function(FleetMapState) _emitState;
  final bool Function() _isClosed;
  final FetchFleetDevices _fetchDevices;
  final ObserveTracker _observeTracker;
  final Set<String> _accessibleDeviceIds = {};
  bool _initialized = false;

  void initialize() {
    if (_initialized || _isClosed()) return;
    _initialized = true;
    _observeTracker(
      onTelemetry: _onTelemetry,
      onGeofenceAlert: _onGeofenceAlert,
      onConnectionStatus: _onConnectionStatus,
      onFailure: (failure) {
        if (!_isClosed()) {
          _emitState(_readState().copyWith(socketError: failure.message));
        }
      },
    );
    unawaited(loadDevices(initial: true));
  }

  Future<void> loadDevices({bool initial = false}) async {
    if (_isClosed()) return;
    if (!initial) {
      _emitState(
        _readState().copyWith(
          isLoadingDevices: true,
          clearDeviceLoadError: true,
        ),
      );
    }
    final result = await _fetchDevices();
    if (_isClosed()) return;
    result.fold(
      (failure) {
        _accessibleDeviceIds.clear();
        _emitState(
          _readState().copyWith(
            vehicles: const {},
            isLoadingDevices: false,
            deviceLoadError: failure.message,
          ),
        );
      },
      (devices) {
        _accessibleDeviceIds
          ..clear()
          ..addAll(devices.map((device) => device.id));
        final currentVehicles = _readState().vehicles;
        final vehicles = {
          for (final device in devices)
            device.id: currentVehicles[device.id] ?? _fromDevice(device),
        };
        _emitState(
          _readState().copyWith(
            vehicles: vehicles,
            isLoadingDevices: false,
            clearDeviceLoadError: true,
          ),
        );
      },
    );
  }

  void setSearchQuery(String query) {
    if (!_isClosed()) _emitState(_readState().copyWith(searchQuery: query));
  }

  void stopFollowing() {
    if (!_isClosed()) {
      _emitState(_readState().copyWith(clearFollowDeviceId: true));
    }
  }

  void _onTelemetry(TelemetryUpdate update) {
    if (_isClosed() || !_accessibleDeviceIds.contains(update.deviceId)) return;
    final current = _readState();
    final vehicles = Map<String, VehicleTelemetry>.of(current.vehicles);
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
    _emitState(
      current.copyWith(
        vehicles: vehicles,
        lastUpdate: DateTime.now(),
        lastTelemetryDeviceId: update.deviceId,
        clearSocketError: true,
      ),
    );
  }

  void _onGeofenceAlert(GeofenceEvent event) {
    if (_isClosed()) return;
    final recent = [
      event,
      ..._readState().recentGeofenceAlerts,
    ].take(20).toList();
    _emitState(
      _readState().copyWith(
        recentGeofenceAlerts: recent,
        lastGeofenceAlert: event,
        clearSocketError: true,
      ),
    );
  }

  void _onConnectionStatus(TrackerConnectionStatus status) {
    if (!_isClosed()) {
      _emitState(_readState().copyWith(connectionStatus: status));
    }
  }

  VehicleTelemetry _fromDevice(FleetDevice device) => VehicleTelemetry(
    deviceId: device.id,
    name: device.name,
    position: device.position,
    lastSeenAt: device.lastSeenAt,
  );

  Future<void> dispose() => _observeTracker.dispose();
}
