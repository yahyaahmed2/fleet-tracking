import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:client/src/features/history/domain/entities/fleet_history_point.dart';

abstract final class HistoryPlayback {
  static Duration playbackDurationFor(List<FleetHistoryPoint> points) {
    if (points.isEmpty) return Duration.zero;
    final start = points.first.recordedAt;
    final end = points.last.recordedAt;
    if (start != null && end != null && end.isAfter(start)) {
      return end.difference(start);
    }
    if (points.length > 1) {
      return Duration(milliseconds: (points.length - 1) * 1000);
    }
    return const Duration(seconds: 1);
  }

  static LatLng positionAt({
    required List<FleetHistoryPoint> points,
    required double progress,
  }) {
    if (points.length == 1) {
      return LatLng(points.first.latitude, points.first.longitude);
    }
    final pointOffset = _pointOffsetAt(points, progress);
    final index = pointOffset.floor().clamp(0, points.length - 2);
    final segmentProgress = pointOffset - index;
    final from = points[index];
    final to = points[index + 1];
    return LatLng(
      from.latitude + (to.latitude - from.latitude) * segmentProgress,
      from.longitude + (to.longitude - from.longitude) * segmentProgress,
    );
  }

  static DateTime? timeAt({
    required List<FleetHistoryPoint> points,
    required double progress,
  }) {
    if (points.isEmpty) return null;
    final start = points.first.recordedAt;
    final end = points.last.recordedAt;
    if (start != null && end != null && end.isAfter(start)) {
      return start.add(
        Duration(
          microseconds: (end.difference(start).inMicroseconds * progress)
              .round(),
        ),
      );
    }
    final index = _pointOffsetAt(
      points,
      progress,
    ).round().clamp(0, points.length - 1);
    return points[index].recordedAt;
  }

  static double _pointOffsetAt(
    List<FleetHistoryPoint> points,
    double progress,
  ) {
    final start = points.first.recordedAt;
    final end = points.last.recordedAt;
    if (start != null && end != null && end.isAfter(start)) {
      final target = start.add(
        Duration(
          microseconds: (end.difference(start).inMicroseconds * progress)
              .round(),
        ),
      );
      for (var index = 1; index < points.length; index++) {
        final nextTime = points[index].recordedAt;
        final previousTime = points[index - 1].recordedAt;
        if (nextTime == null ||
            previousTime == null ||
            target.isAfter(nextTime)) {
          continue;
        }
        final segmentDuration = nextTime.difference(previousTime);
        final segmentProgress = segmentDuration.inMicroseconds == 0
            ? 1.0
            : target.difference(previousTime).inMicroseconds /
                  segmentDuration.inMicroseconds;
        return index - 1 + segmentProgress.clamp(0.0, 1.0);
      }
      return (points.length - 1).toDouble();
    }
    return (points.length - 1) * progress;
  }
}
