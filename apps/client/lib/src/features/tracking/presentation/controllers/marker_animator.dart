import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:client/src/core/domain/entities/geo_point.dart';
import 'package:client/src/features/tracking/domain/entities/vehicle_telemetry.dart';

class MarkerAnimator extends ChangeNotifier {
  MarkerAnimator({required TickerProvider vsync}) {
    _ticker = vsync.createTicker(_tick);
  }

  static const Duration _defaultDuration = Duration(milliseconds: 800);

  final Map<String, LatLng> _positions = {};
  final Map<String, LatLng> _observedPositions = {};
  final Map<String, double> _rotations = {};
  final Map<String, double> _observedRotations = {};
  final Map<String, _MarkerTransition> _transitions = {};
  late final Ticker _ticker;
  Duration _elapsed = Duration.zero;
  late final Map<String, LatLng> _readOnlyPositions = UnmodifiableMapView(
    _positions,
  );
  late final Map<String, double> _readOnlyRotations = UnmodifiableMapView(
    _rotations,
  );

  Map<String, LatLng> get positions => _readOnlyPositions;
  Map<String, double> get rotations => _readOnlyRotations;

  void seed(Iterable<VehicleTelemetry> vehicles) {
    for (final vehicle in vehicles) {
      _observedPositions.putIfAbsent(
        vehicle.deviceId,
        () => _toLatLng(vehicle.position),
      );
      final heading = vehicle.heading;
      if (heading != null) {
        _observedRotations.putIfAbsent(
          vehicle.deviceId,
          () => _normalizeRotation(heading),
        );
      }
    }
  }

  void animateTo(VehicleTelemetry vehicle) {
    animateToPosition(
      vehicle.deviceId,
      _toLatLng(vehicle.position),
      fallbackRotation: vehicle.heading,
    );
  }

  void animateToPosition(
    String deviceId,
    LatLng nextPosition, {
    Duration duration = _defaultDuration,
    double? fallbackRotation,
  }) {
    final currentPosition =
        _positions[deviceId] ?? _observedPositions[deviceId];
    _observedPositions[deviceId] = nextPosition;
    if (currentPosition == null) {
      _positions[deviceId] = nextPosition;
      final rotation = _normalizeRotation(fallbackRotation ?? 0);
      _rotations[deviceId] = rotation;
      _observedRotations[deviceId] = rotation;
      _notifyChanged();
      return;
    }

    final currentRotation =
        _rotations[deviceId] ?? _observedRotations[deviceId] ?? 0;
    final targetRotation = currentPosition == nextPosition
        ? _normalizeRotation(fallbackRotation ?? currentRotation)
        : bearingBetween(currentPosition, nextPosition);
    _observedRotations[deviceId] = targetRotation;

    if (duration <= Duration.zero) {
      _transitions.remove(deviceId);
      _positions[deviceId] = nextPosition;
      _rotations[deviceId] = targetRotation;
      if (_transitions.isEmpty) _ticker.stop();
      _notifyChanged();
      return;
    }

    if (!_ticker.isActive) _elapsed = Duration.zero;
    _transitions[deviceId] = _MarkerTransition(
      fromPosition: currentPosition,
      toPosition: nextPosition,
      fromRotation: currentRotation,
      toRotation: targetRotation,
      startedAt: _elapsed,
      duration: duration,
    );
    if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  void remove(String deviceId) {
    _positions.remove(deviceId);
    _observedPositions.remove(deviceId);
    _rotations.remove(deviceId);
    _observedRotations.remove(deviceId);
    _transitions.remove(deviceId);
    if (_transitions.isEmpty) _ticker.stop();
    _notifyChanged();
  }

  void _tick(Duration elapsed) {
    _elapsed = elapsed;
    final completed = <String>[];
    for (final entry in _transitions.entries) {
      final transition = entry.value;
      final progress =
          ((elapsed - transition.startedAt).inMicroseconds /
                  transition.duration.inMicroseconds)
              .clamp(0.0, 1.0)
              .toDouble();
      _positions[entry.key] = _interpolatePosition(
        transition.fromPosition,
        transition.toPosition,
        progress,
      );
      _rotations[entry.key] = interpolateRotation(
        transition.fromRotation,
        transition.toRotation,
        progress,
      );
      if (progress == 1) completed.add(entry.key);
    }
    for (final deviceId in completed) {
      _transitions.remove(deviceId);
    }
    _notifyChanged();
  }

  void _notifyChanged() => notifyListeners();

  static double bearingBetween(LatLng from, LatLng to) {
    final latitudeFrom = _toRadians(from.latitude);
    final latitudeTo = _toRadians(to.latitude);
    final longitudeDelta = _toRadians(to.longitude - from.longitude);
    final y = math.sin(longitudeDelta) * math.cos(latitudeTo);
    final x =
        math.cos(latitudeFrom) * math.sin(latitudeTo) -
        math.sin(latitudeFrom) *
            math.cos(latitudeTo) *
            math.cos(longitudeDelta);
    return _normalizeRotation(_toDegrees(math.atan2(y, x)));
  }

  static double interpolateRotation(double from, double to, double progress) {
    final delta = ((to - from + 540) % 360) - 180;
    return _normalizeRotation(from + delta * progress);
  }

  static LatLng _interpolatePosition(LatLng from, LatLng to, double progress) =>
      LatLng(
        from.latitude + (to.latitude - from.latitude) * progress,
        from.longitude + (to.longitude - from.longitude) * progress,
      );

  static double _toRadians(double degrees) => degrees * math.pi / 180;
  static double _toDegrees(double radians) => radians * 180 / math.pi;
  static double _normalizeRotation(double degrees) => degrees % 360;

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  static LatLng _toLatLng(GeoPoint point) =>
      LatLng(point.latitude, point.longitude);
}

class _MarkerTransition {
  const _MarkerTransition({
    required this.fromPosition,
    required this.toPosition,
    required this.fromRotation,
    required this.toRotation,
    required this.startedAt,
    required this.duration,
  });

  final LatLng fromPosition;
  final LatLng toPosition;
  final double fromRotation;
  final double toRotation;
  final Duration startedAt;
  final Duration duration;
}
