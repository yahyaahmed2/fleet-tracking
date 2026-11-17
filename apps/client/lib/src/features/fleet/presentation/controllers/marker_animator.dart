import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../domain/entities/geo_point.dart';
import '../../domain/entities/vehicle_telemetry.dart';

class MarkerAnimator extends ChangeNotifier {
  MarkerAnimator({required TickerProvider vsync}) {
    _ticker = vsync.createTicker(_tick);
  }

  static const Duration _duration = Duration(milliseconds: 800);

  final Map<String, LatLng> _positions = {};
  final Map<String, LatLng> _observedPositions = {};
  final Map<String, _MarkerTransition> _transitions = {};
  late final Ticker _ticker;
  Duration _elapsed = Duration.zero;
  late final Map<String, LatLng> _readOnlyPositions = UnmodifiableMapView(
    _positions,
  );

  Map<String, LatLng> get positions => _readOnlyPositions;

  void seed(Iterable<VehicleTelemetry> vehicles) {
    for (final vehicle in vehicles) {
      _observedPositions.putIfAbsent(
        vehicle.deviceId,
        () => _toLatLng(vehicle.position),
      );
    }
  }

  void animateTo(VehicleTelemetry vehicle) {
    final deviceId = vehicle.deviceId;
    final nextPosition = _toLatLng(vehicle.position);
    final currentPosition =
        _positions[deviceId] ?? _observedPositions[deviceId];
    _observedPositions[deviceId] = nextPosition;
    if (currentPosition == null) {
      _positions[deviceId] = nextPosition;
      _notifyChanged();
      return;
    }
    if (!_ticker.isActive) {
      _elapsed = Duration.zero;
      _ticker.start();
    }
    _transitions[deviceId] = _MarkerTransition(
      from: currentPosition,
      to: nextPosition,
      startedAt: _elapsed,
    );
  }

  void _tick(Duration elapsed) {
    _elapsed = elapsed;
    final completed = <String>[];
    for (final entry in _transitions.entries) {
      final transition = entry.value;
      final progress =
          ((elapsed - transition.startedAt).inMicroseconds /
                  _duration.inMicroseconds)
              .clamp(0.0, 1.0)
              .toDouble();
      _positions[entry.key] = LatLng(
        transition.from.latitude +
            (transition.to.latitude - transition.from.latitude) * progress,
        transition.from.longitude +
            (transition.to.longitude - transition.from.longitude) * progress,
      );
      if (progress == 1) completed.add(entry.key);
    }
    for (final deviceId in completed) {
      _transitions.remove(deviceId);
    }
    _notifyChanged();
    if (_transitions.isEmpty) _ticker.stop();
  }

  void _notifyChanged() => notifyListeners();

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
    required this.from,
    required this.to,
    required this.startedAt,
  });

  final LatLng from;
  final LatLng to;
  final Duration startedAt;
}
