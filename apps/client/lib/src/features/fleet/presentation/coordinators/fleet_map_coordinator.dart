import 'dart:async';

import 'package:client/src/core/errors/either.dart';
import 'package:client/src/core/errors/failure.dart';
import 'package:client/src/features/geofences/domain/entities/fleet_geofence.dart';
import 'package:client/src/core/domain/entities/geo_point.dart';
import 'package:client/src/features/tracking/domain/entities/vehicle_telemetry.dart';
import 'package:client/src/features/devices/domain/use_cases/add_simulated_device.dart';
import 'package:client/src/features/devices/domain/use_cases/fetch_fleet_devices.dart';
import 'package:client/src/features/history/domain/use_cases/fetch_fleet_history.dart';
import 'package:client/src/features/history/domain/use_cases/fetch_fleet_history_days.dart';
import 'package:client/src/features/geofences/domain/use_cases/manage_fleet_geofences.dart';
import 'package:client/src/features/tracking/domain/use_cases/observe_tracker.dart';
import 'package:client/src/features/fleet/presentation/cubit/fleet_map_state.dart';

import 'fleet_devices_coordinator.dart';
import 'geofence_coordinator.dart';
import 'history_playback_coordinator.dart';

/// Presentation facade that routes map actions to focused feature coordinators.
class FleetMapCoordinator {
  FleetMapCoordinator(
    FleetMapState Function() readState,
    void Function(FleetMapState) emitState,
    bool Function() isClosed,
    FetchFleetDevices fetchDevices,
    FetchFleetHistory fetchHistory,
    FetchFleetHistoryDays fetchHistoryDays,
    ObserveTracker observeTracker,
    ManageFleetGeofences manageGeofences,
    AddSimulatedDevice addSimulatedDevice,
  ) : _devices = FleetDevicesCoordinator(
        readState,
        emitState,
        isClosed,
        fetchDevices,
        observeTracker,
      ),
      _geofences = GeofenceCoordinator(
        readState,
        emitState,
        isClosed,
        manageGeofences,
      ),
      _history = HistoryPlaybackCoordinator(
        readState,
        emitState,
        isClosed,
        fetchHistory,
        fetchHistoryDays,
        manageGeofences,
      ),
      _addSimulatedDevice = addSimulatedDevice;

  final FleetDevicesCoordinator _devices;
  final GeofenceCoordinator _geofences;
  final HistoryPlaybackCoordinator _history;
  final AddSimulatedDevice _addSimulatedDevice;

  Future<Either<Failure, void>> addSimulatedDevice({
    required String deviceId,
    required String name,
    required String imei,
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) => _addSimulatedDevice(
    deviceId: deviceId,
    name: name,
    imei: imei,
    startLat: startLat,
    startLng: startLng,
    endLat: endLat,
    endLng: endLng,
  );

  void initialize() {
    _devices.initialize();
    unawaited(_geofences.loadGeofences());
  }

  Future<void> loadDevices({bool initial = false}) =>
      _devices.loadDevices(initial: initial);
  void setSearchQuery(String query) => _devices.setSearchQuery(query);
  Future<void> loadGeofences() => _geofences.loadGeofences();

  Future<Either<Failure, void>> createCircleGeofence({
    required String name,
    required GeoPoint center,
    required double radiusMeters,
  }) => _geofences.createCircleGeofence(
    name: name,
    center: center,
    radiusMeters: radiusMeters,
  );

  Future<Either<Failure, void>> createPolygonGeofence({
    required String name,
    required List<GeoPoint> vertices,
  }) => _geofences.createPolygonGeofence(name: name, vertices: vertices);

  Future<Either<Failure, void>> createGeofence(FleetGeofence geofence) =>
      _geofences.createGeofence(geofence);
  Future<Either<Failure, void>> updateGeofence(
    FleetGeofence geofence, {
    String? name,
    bool? active,
  }) => _geofences.updateGeofence(geofence, name: name, active: active);
  Future<Either<Failure, void>> assignGeofenceDevices(
    FleetGeofence geofence,
    List<String> deviceIds,
  ) => _geofences.assignGeofenceDevices(geofence, deviceIds);
  Future<Either<Failure, void>> deleteGeofence(FleetGeofence geofence) =>
      _geofences.deleteGeofence(geofence);

  Future<void> focusVehicle(VehicleTelemetry vehicle) =>
      _history.focusVehicle(vehicle);
  Future<void> loadHistoryDays(String deviceId) =>
      _history.loadHistoryDays(deviceId);
  void selectHistoryDay(DateTime day) => _history.selectHistoryDay(day);
  Future<void> loadHistory(VehicleTelemetry vehicle, {required DateTime day}) =>
      _history.loadHistory(vehicle, day: day);
  void pauseHistoryPlayback() => _history.pauseHistoryPlayback();
  void resumeHistoryPlayback() => _history.resumeHistoryPlayback();
  void seekHistoryPlayback(double progress) =>
      _history.seekHistoryPlayback(progress);
  void setHistoryPlaybackSpeed(double speed) =>
      _history.setHistoryPlaybackSpeed(speed);
  void exitHistoryPlayback() => _history.exitHistoryPlayback();
  void stopFollowing() => _devices.stopFollowing();

  Future<void> dispose() async {
    await _devices.dispose();
    _history.dispose();
  }
}
