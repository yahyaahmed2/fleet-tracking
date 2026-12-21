import 'package:flutter_bloc/flutter_bloc.dart';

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
import 'package:client/src/features/fleet/presentation/coordinators/fleet_map_coordinator.dart';

import 'fleet_map_state.dart';

class FleetMapCubit extends Cubit<FleetMapState> {
  FleetMapCubit(
    FetchFleetDevices fetchDevices,
    FetchFleetHistory fetchHistory,
    FetchFleetHistoryDays fetchHistoryDays,
    ObserveTracker observeTracker,
    ManageFleetGeofences manageGeofences,
    AddSimulatedDevice addSimulatedDevice,
  ) : super(FleetMapState()) {
    _coordinator = FleetMapCoordinator(
      () => state,
      emit,
      () => isClosed,
      fetchDevices,
      fetchHistory,
      fetchHistoryDays,
      observeTracker,
      manageGeofences,
      addSimulatedDevice,
    );
  }

  late final FleetMapCoordinator _coordinator;

  Future<Either<Failure, void>> addSimulatedDevice({
    required String deviceId,
    required String name,
    required String imei,
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) => _coordinator.addSimulatedDevice(
    deviceId: deviceId,
    name: name,
    imei: imei,
    startLat: startLat,
    startLng: startLng,
    endLat: endLat,
    endLng: endLng,
  );

  void initialize() => _coordinator.initialize();

  Future<void> loadDevices({bool initial = false}) =>
      _coordinator.loadDevices(initial: initial);

  void setSearchQuery(String query) => _coordinator.setSearchQuery(query);

  Future<void> loadGeofences() => _coordinator.loadGeofences();

  Future<Either<Failure, void>> createCircleGeofence({
    required String name,
    required GeoPoint center,
    required double radiusMeters,
  }) => _coordinator.createCircleGeofence(
    name: name,
    center: center,
    radiusMeters: radiusMeters,
  );

  Future<Either<Failure, void>> createPolygonGeofence({
    required String name,
    required List<GeoPoint> vertices,
  }) => _coordinator.createPolygonGeofence(name: name, vertices: vertices);

  Future<Either<Failure, void>> createGeofence(FleetGeofence geofence) =>
      _coordinator.createGeofence(geofence);

  Future<Either<Failure, void>> updateGeofence(
    FleetGeofence geofence, {
    String? name,
    bool? active,
  }) => _coordinator.updateGeofence(geofence, name: name, active: active);

  Future<Either<Failure, void>> assignGeofenceDevices(
    FleetGeofence geofence,
    List<String> deviceIds,
  ) => _coordinator.assignGeofenceDevices(geofence, deviceIds);

  Future<Either<Failure, void>> deleteGeofence(FleetGeofence geofence) =>
      _coordinator.deleteGeofence(geofence);

  Future<void> focusVehicle(VehicleTelemetry vehicle) =>
      _coordinator.focusVehicle(vehicle);

  Future<void> loadHistoryDays(String deviceId) =>
      _coordinator.loadHistoryDays(deviceId);

  void selectHistoryDay(DateTime day) => _coordinator.selectHistoryDay(day);

  Future<void> loadHistory(VehicleTelemetry vehicle, {required DateTime day}) =>
      _coordinator.loadHistory(vehicle, day: day);

  void pauseHistoryPlayback() => _coordinator.pauseHistoryPlayback();

  void resumeHistoryPlayback() => _coordinator.resumeHistoryPlayback();

  void seekHistoryPlayback(double progress) =>
      _coordinator.seekHistoryPlayback(progress);

  void setHistoryPlaybackSpeed(double speed) =>
      _coordinator.setHistoryPlaybackSpeed(speed);

  void exitHistoryPlayback() => _coordinator.exitHistoryPlayback();

  void stopFollowing() => _coordinator.stopFollowing();

  @override
  Future<void> close() async {
    await _coordinator.dispose();
    await super.close();
  }
}
