import 'dart:async';

import '../../../../core/errors/either.dart';
import '../../../../core/errors/failure.dart';
import '../../domain/entities/fleet_device.dart';
import '../utils/history_playback.dart';
import '../../domain/entities/fleet_geofence.dart';
import '../../domain/entities/geo_point.dart';
import '../../domain/entities/geofence_event.dart';
import '../../domain/entities/telemetry_update.dart';
import '../../domain/entities/tracker_connection_status.dart';
import '../../domain/entities/vehicle_telemetry.dart';
import '../../domain/use_cases/add_simulated_device.dart';
import '../../domain/use_cases/fetch_fleet_devices.dart';
import '../../domain/use_cases/fetch_fleet_history.dart';
import '../../domain/use_cases/fetch_fleet_history_days.dart';
import '../../domain/use_cases/manage_fleet_geofences.dart';
import '../../domain/use_cases/observe_tracker.dart';
import '../cubit/fleet_map_state.dart';

class FleetMapCoordinator {
  static const Duration _playbackTick = Duration(milliseconds: 100);

  FleetMapCoordinator(
    this._readState,
    this._emitState,
    this._isClosed,
    this._fetchDevices,
    this._fetchHistory,
    this._fetchHistoryDays,
    this._observeTracker,
    this._manageGeofences,
    this._addSimulatedDevice,
  );

  final FleetMapState Function() _readState;
  final void Function(FleetMapState) _emitState;
  final bool Function() _isClosed;
  final FetchFleetDevices _fetchDevices;
  final FetchFleetHistory _fetchHistory;
  final FetchFleetHistoryDays _fetchHistoryDays;
  final ObserveTracker _observeTracker;
  final ManageFleetGeofences _manageGeofences;
  final AddSimulatedDevice _addSimulatedDevice;

  Timer? _playbackTimer;
  int _historyRequestId = 0;
  int _historyDaysRequestId = 0;
  bool _initialized = false;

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
    if (_initialized || _isClosed()) return;
    _initialized = true;
    _observeTracker(
      onTelemetry: _onTelemetry,
      onGeofenceAlert: _onGeofenceAlert,
      onConnectionStatus: _onConnectionStatus,
      onFailure: _onSocketFailure,
    );
    unawaited(loadDevices(initial: true));
    unawaited(loadGeofences());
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
      (failure) => _emitState(
        _readState().copyWith(
          isLoadingDevices: false,
          deviceLoadError: failure.message,
        ),
      ),
      (devices) {
        final vehicles = Map<String, VehicleTelemetry>.of(
          _readState().vehicles,
        );
        for (final device in devices) {
          vehicles.putIfAbsent(device.id, () => _fromDevice(device));
        }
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
    if (_isClosed()) return;
    _emitState(_readState().copyWith(searchQuery: query));
  }

  Future<void> loadGeofences() async {
    if (_isClosed()) return;
    _emitState(
      _readState().copyWith(isLoadingGeofences: true, clearGeofenceError: true),
    );
    final result = await _manageGeofences.fetch();
    if (_isClosed()) return;
    result.fold(
      (failure) => _emitState(
        _readState().copyWith(
          isLoadingGeofences: false,
          geofenceError: failure.message,
        ),
      ),
      (geofences) => _emitState(
        _readState().copyWith(
          geofences: geofences,
          isLoadingGeofences: false,
          clearGeofenceError: true,
        ),
      ),
    );
  }

  Future<bool> createCircleGeofence({
    required String name,
    required GeoPoint center,
    required double radiusMeters,
  }) => createGeofence(
    FleetGeofence(
      name: name,
      shape: GeofenceShape.circle,
      center: center,
      radiusMeters: radiusMeters,
    ),
  );

  Future<bool> createPolygonGeofence({
    required String name,
    required List<GeoPoint> vertices,
  }) => createGeofence(
    FleetGeofence(name: name, shape: GeofenceShape.polygon, vertices: vertices),
  );

  Future<bool> createGeofence(FleetGeofence geofence) =>
      _runGeofenceMutation(() async {
        final result = await _manageGeofences.create(geofence);
        return result.map(
          (created) => _emitState(
            _readState().copyWith(
              geofences: [created, ..._readState().geofences],
            ),
          ),
        );
      });

  Future<bool> updateGeofence(
    FleetGeofence geofence, {
    String? name,
    bool? active,
  }) => _runGeofenceMutation(() async {
    final id = geofence.id;
    if (id == null) {
      return Left(ValidationFailure('Cannot update an unsaved geofence.'));
    }
    final result = await _manageGeofences.update(
      id,
      name: name,
      active: active,
    );
    return result.map(
      (updated) => _emitState(
        _readState().copyWith(geofences: _replaceGeofence(updated)),
      ),
    );
  });

  Future<bool> assignGeofenceDevices(
    FleetGeofence geofence,
    List<String> deviceIds,
  ) => _runGeofenceMutation(() async {
    final id = geofence.id;
    if (id == null) {
      return Left(ValidationFailure('Cannot assign an unsaved geofence.'));
    }
    final result = await _manageGeofences.assignDevices(id, deviceIds);
    return result.map(
      (updated) => _emitState(
        _readState().copyWith(geofences: _replaceGeofence(updated)),
      ),
    );
  });

  Future<bool> deleteGeofence(FleetGeofence geofence) =>
      _runGeofenceMutation(() async {
        final id = geofence.id;
        if (id == null) {
          return Left(ValidationFailure('Cannot delete an unsaved geofence.'));
        }
        final result = await _manageGeofences.delete(id);
        return result.map(
          (_) => _emitState(
            _readState().copyWith(
              geofences: _readState().geofences
                  .where((item) => item.id != id)
                  .toList(),
            ),
          ),
        );
      });

  List<FleetGeofence> _replaceGeofence(FleetGeofence replacement) => [
    for (final geofence in _readState().geofences)
      if (geofence.id == replacement.id) replacement else geofence,
  ];

  Future<bool> _runGeofenceMutation(
    Future<Either<Failure, void>> Function() action,
  ) async {
    if (_isClosed()) return false;
    _emitState(
      _readState().copyWith(isSavingGeofence: true, clearGeofenceError: true),
    );
    final result = await action();
    if (_isClosed()) return false;
    return result.fold(
      (failure) {
        _emitState(
          _readState().copyWith(
            isSavingGeofence: false,
            geofenceError: failure.message,
          ),
        );
        return false;
      },
      (_) {
        _emitState(
          _readState().copyWith(
            isSavingGeofence: false,
            clearGeofenceError: true,
          ),
        );
        return true;
      },
    );
  }

  Future<void> focusVehicle(VehicleTelemetry vehicle) async {
    if (_isClosed()) return;
    _historyRequestId++;
    _playbackTimer?.cancel();
    _playbackTimer = null;
    _emitState(
      _readState().copyWith(
        selectedDeviceId: vehicle.deviceId,
        followDeviceId: vehicle.deviceId,
        historyPoints: const [],
        geofenceEvents: const [],
        historyDays: const [],
        clearHistoryDaysError: true,
        clearHistoryError: true,
        clearHistoryPlayback: true,
        isLoadingHistory: false,
        isLoadingHistoryDays: true,
        clearSelectedHistoryDay: true,
        isHistoryPlaying: false,
        historyPlaybackProgress: 0,
      ),
    );
    await loadHistoryDays(vehicle.deviceId);
  }

  Future<void> loadHistoryDays(String deviceId) async {
    if (_isClosed()) return;
    final requestId = ++_historyDaysRequestId;
    final result = await _fetchHistoryDays(deviceId);
    if (_isClosed() ||
        requestId != _historyDaysRequestId ||
        _readState().selectedDeviceId != deviceId) {
      return;
    }
    result.fold(
      (failure) => _emitState(
        _readState().copyWith(
          historyDays: const [],
          clearSelectedHistoryDay: true,
          isLoadingHistoryDays: false,
          historyDaysError: failure.message,
        ),
      ),
      (days) => _emitState(
        _readState().copyWith(
          historyDays: days,
          selectedHistoryDay: days.isNotEmpty ? days.first : null,
          clearSelectedHistoryDay: days.isEmpty,
          isLoadingHistoryDays: false,
          clearHistoryDaysError: true,
        ),
      ),
    );
  }

  void selectHistoryDay(DateTime day) {
    if (_isClosed()) return;
    final availableDay = _readState().historyDays
        .where((available) => available.isAtSameMomentAs(day))
        .firstOrNull;
    if (availableDay == null) return;
    _emitState(_readState().copyWith(selectedHistoryDay: availableDay));
  }

  Future<void> loadHistory(
    VehicleTelemetry vehicle, {
    required DateTime day,
  }) async {
    if (_isClosed()) return;
    _playbackTimer?.cancel();
    _playbackTimer = null;
    final deviceId = vehicle.deviceId;
    final from = DateTime.utc(day.year, day.month, day.day);
    final to = from
        .add(const Duration(days: 1))
        .subtract(const Duration(milliseconds: 1));
    final requestId = ++_historyRequestId;
    _emitState(
      _readState().copyWith(
        selectedDeviceId: deviceId,
        selectedHistoryDay: from,
        historyPlaybackDeviceId: deviceId,
        historyPoints: const [],
        geofenceEvents: const [],
        isLoadingHistory: true,
        isHistoryPlaying: false,
        historyPlaybackProgress: 0,
        clearHistoryError: true,
      ),
    );
    final result = await _fetchHistory(deviceId, from: from, to: to);
    if (_isClosed() ||
        requestId != _historyRequestId ||
        _readState().historyPlaybackDeviceId != deviceId) {
      return;
    }
    if (result.isLeft) {
      _emitState(
        _readState().copyWith(
          historyPoints: const [],
          geofenceEvents: const [],
          isLoadingHistory: false,
          isHistoryPlaying: false,
          historyError: result.left.message,
        ),
      );
      return;
    }
    final points = result.right;
    final eventsResult = await _manageGeofences.fetchEvents(
      deviceId: deviceId,
      from: from,
      to: to,
    );
    if (_isClosed() ||
        requestId != _historyRequestId ||
        _readState().historyPlaybackDeviceId != deviceId) {
      return;
    }
    final (geofenceEvents, eventLoadError) = switch (eventsResult) {
      Left(value: final failure) => (<GeofenceEvent>[], failure.message),
      Right(value: final events) => (events, null),
    };
    _emitState(
      _readState().copyWith(
        historyPoints: points,
        geofenceEvents: geofenceEvents,
        isLoadingHistory: false,
        isHistoryPlaying: points.isNotEmpty,
        clearHistoryError: true,
        geofenceError: eventLoadError,
        clearGeofenceError: eventLoadError == null,
      ),
    );
    if (points.isNotEmpty) _startHistoryPlayback();
  }

  void pauseHistoryPlayback() {
    if (_isClosed() || !_readState().isHistoryPlaying) return;
    _playbackTimer?.cancel();
    _playbackTimer = null;
    _emitState(_readState().copyWith(isHistoryPlaying: false));
  }

  void resumeHistoryPlayback() {
    final state = _readState();
    if (_isClosed() ||
        state.historyPlaybackDeviceId == null ||
        state.historyPoints.isEmpty ||
        state.isHistoryPlaying) {
      return;
    }
    _emitState(state.copyWith(isHistoryPlaying: true));
    _startHistoryPlayback();
  }

  void seekHistoryPlayback(double progress) {
    if (_isClosed() || _readState().historyPlaybackDeviceId == null) return;
    final nextProgress = progress.clamp(0.0, 1.0);
    if (nextProgress >= 1) {
      exitHistoryPlayback();
      return;
    }
    _emitState(_readState().copyWith(historyPlaybackProgress: nextProgress));
  }

  void setHistoryPlaybackSpeed(double speed) {
    if (_isClosed() || !const [0.5, 1, 2, 4, 8].contains(speed)) return;
    _emitState(_readState().copyWith(historyPlaybackSpeed: speed));
  }

  void exitHistoryPlayback() {
    if (_isClosed()) return;
    _playbackTimer?.cancel();
    _playbackTimer = null;
    _historyRequestId++;
    _emitState(
      _readState().copyWith(
        historyPoints: const [],
        clearHistoryPlayback: true,
        isLoadingHistory: false,
        isHistoryPlaying: false,
        historyPlaybackProgress: 0,
      ),
    );
  }

  void stopFollowing() {
    if (_isClosed()) return;
    _emitState(_readState().copyWith(clearFollowDeviceId: true));
  }

  void _startHistoryPlayback() {
    _playbackTimer?.cancel();
    final initialState = _readState();
    final playbackDuration = HistoryPlayback.playbackDurationFor(
      initialState.historyPoints,
    );
    if (playbackDuration <= Duration.zero) {
      _playbackTimer = null;
      return;
    }
    _playbackTimer = Timer.periodic(_playbackTick, (_) {
      final state = _readState();
      if (_isClosed() || !state.isHistoryPlaying) {
        _playbackTimer?.cancel();
        _playbackTimer = null;
        return;
      }
      final duration = HistoryPlayback.playbackDurationFor(state.historyPoints);
      if (duration <= Duration.zero) {
        _playbackTimer?.cancel();
        _playbackTimer = null;
        return;
      }
      final nextProgress =
          state.historyPlaybackProgress +
          _playbackTick.inMicroseconds /
              duration.inMicroseconds *
              state.historyPlaybackSpeed;
      if (nextProgress >= 1) {
        exitHistoryPlayback();
        return;
      }
      _emitState(state.copyWith(historyPlaybackProgress: nextProgress));
    });
  }

  void _onSocketFailure(Failure failure) {
    if (_isClosed()) return;
    _emitState(_readState().copyWith(socketError: failure.message));
  }

  void _onConnectionStatus(TrackerConnectionStatus status) {
    if (_isClosed()) return;
    _emitState(_readState().copyWith(connectionStatus: status));
  }

  void _onTelemetry(TelemetryUpdate update) {
    if (_isClosed()) return;
    _applyTelemetry(update);
  }

  void _applyTelemetry(TelemetryUpdate update) {
    final currentState = _readState();
    final vehicles = Map<String, VehicleTelemetry>.of(currentState.vehicles);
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
      currentState.copyWith(
        vehicles: vehicles,
        lastUpdate: DateTime.now(),
        lastTelemetryDeviceId: update.deviceId,
        clearSocketError: true,
      ),
    );
  }

  void _onGeofenceAlert(GeofenceEvent event) {
    if (_isClosed()) return;
    final recentAlerts = [
      event,
      ..._readState().recentGeofenceAlerts,
    ].take(20).toList();
    _emitState(
      _readState().copyWith(
        recentGeofenceAlerts: recentAlerts,
        lastGeofenceAlert: event,
        clearSocketError: true,
      ),
    );
  }

  VehicleTelemetry _fromDevice(FleetDevice device) => VehicleTelemetry(
    deviceId: device.id,
    name: device.name,
    position: device.position,
    lastSeenAt: device.lastSeenAt,
  );

  Future<void> dispose() async {
    _playbackTimer?.cancel();
    await _observeTracker.dispose();
  }
}
