import 'dart:async';

import 'package:client/src/core/errors/either.dart';
import 'package:client/src/features/geofences/domain/entities/geofence_event.dart';
import 'package:client/src/features/tracking/domain/entities/vehicle_telemetry.dart';
import 'package:client/src/features/history/domain/use_cases/fetch_fleet_history.dart';
import 'package:client/src/features/history/domain/use_cases/fetch_fleet_history_days.dart';
import 'package:client/src/features/geofences/domain/use_cases/manage_fleet_geofences.dart';
import 'package:client/src/features/fleet/presentation/cubit/fleet_map_state.dart';
import 'package:client/src/features/history/presentation/utils/history_playback.dart';

/// Owns history selection/loading and the playback clock.
class HistoryPlaybackCoordinator {
  static const Duration _playbackTick = Duration(milliseconds: 100);

  HistoryPlaybackCoordinator(
    this._readState,
    this._emitState,
    this._isClosed,
    this._fetchHistory,
    this._fetchHistoryDays,
    this._manageGeofences,
  );

  final FleetMapState Function() _readState;
  final void Function(FleetMapState) _emitState;
  final bool Function() _isClosed;
  final FetchFleetHistory _fetchHistory;
  final FetchFleetHistoryDays _fetchHistoryDays;
  final ManageFleetGeofences _manageGeofences;

  Timer? _playbackTimer;
  int _historyRequestId = 0;
  int _historyDaysRequestId = 0;

  Future<void> focusVehicle(VehicleTelemetry vehicle) async {
    if (_isClosed()) return;
    _historyRequestId++;
    _cancelPlayback();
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
    final available = _readState().historyDays
        .where((item) => item.isAtSameMomentAs(day))
        .firstOrNull;
    if (available != null) {
      _emitState(_readState().copyWith(selectedHistoryDay: available));
    }
  }

  Future<void> loadHistory(
    VehicleTelemetry vehicle, {
    required DateTime day,
  }) async {
    if (_isClosed()) return;
    _cancelPlayback();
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
    if (!_isCurrentHistoryRequest(requestId, deviceId)) return;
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
    final eventResult = await _manageGeofences.fetchEvents(
      deviceId: deviceId,
      from: from,
      to: to,
    );
    if (!_isCurrentHistoryRequest(requestId, deviceId)) return;
    final (events, eventError) = switch (eventResult) {
      Left(value: final failure) => (<GeofenceEvent>[], failure.message),
      Right(value: final data) => (data, null),
    };
    _emitState(
      _readState().copyWith(
        historyPoints: points,
        geofenceEvents: events,
        isLoadingHistory: false,
        isHistoryPlaying: points.isNotEmpty,
        clearHistoryError: true,
        geofenceError: eventError,
        clearGeofenceError: eventError == null,
      ),
    );
    if (points.isNotEmpty) _startPlayback();
  }

  void pauseHistoryPlayback() {
    if (_isClosed() || !_readState().isHistoryPlaying) return;
    _cancelPlayback();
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
    _startPlayback();
  }

  void seekHistoryPlayback(double progress) {
    if (_isClosed() || _readState().historyPlaybackDeviceId == null) return;
    final next = progress.clamp(0.0, 1.0);
    if (next >= 1) return exitHistoryPlayback();
    _emitState(_readState().copyWith(historyPlaybackProgress: next));
  }

  void setHistoryPlaybackSpeed(double speed) {
    if (!_isClosed() && const [0.5, 1, 2, 4, 8].contains(speed)) {
      _emitState(_readState().copyWith(historyPlaybackSpeed: speed));
    }
  }

  void exitHistoryPlayback() {
    if (_isClosed()) return;
    _cancelPlayback();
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

  bool _isCurrentHistoryRequest(int requestId, String deviceId) =>
      !_isClosed() &&
      requestId == _historyRequestId &&
      _readState().historyPlaybackDeviceId == deviceId;

  void _startPlayback() {
    _cancelPlayback();
    if (HistoryPlayback.playbackDurationFor(_readState().historyPoints) <=
        Duration.zero) {
      return;
    }
    _playbackTimer = Timer.periodic(_playbackTick, (_) {
      final state = _readState();
      if (_isClosed() || !state.isHistoryPlaying) return _cancelPlayback();
      final duration = HistoryPlayback.playbackDurationFor(state.historyPoints);
      if (duration <= Duration.zero) return _cancelPlayback();
      final progress =
          state.historyPlaybackProgress +
          _playbackTick.inMicroseconds /
              duration.inMicroseconds *
              state.historyPlaybackSpeed;
      if (progress >= 1) return exitHistoryPlayback();
      _emitState(state.copyWith(historyPlaybackProgress: progress));
    });
  }

  void _cancelPlayback() {
    _playbackTimer?.cancel();
    _playbackTimer = null;
  }

  void dispose() => _cancelPlayback();
}
