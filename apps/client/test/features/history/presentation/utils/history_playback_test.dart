import 'package:client/src/features/history/domain/entities/fleet_history_point.dart';
import 'package:client/src/features/history/presentation/utils/history_playback.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime.utc(2026, 11, 16);
  final points = [
    FleetHistoryPoint(latitude: 0, longitude: 0, recordedAt: start),
    FleetHistoryPoint(
      latitude: 10,
      longitude: 10,
      recordedAt: start.add(const Duration(minutes: 10)),
    ),
    FleetHistoryPoint(
      latitude: 20,
      longitude: 20,
      recordedAt: start.add(const Duration(minutes: 20)),
    ),
  ];

  test('interpolates position and time using recorded timestamps', () {
    final position = HistoryPlayback.positionAt(points: points, progress: 0.25);

    expect(position.latitude, closeTo(5, 0.000001));
    expect(position.longitude, closeTo(5, 0.000001));
    expect(
      HistoryPlayback.timeAt(points: points, progress: 0.25),
      start.add(const Duration(minutes: 5)),
    );
  });

  test('uses evenly spaced points when timestamps are unavailable', () {
    final pointsWithoutTimes = [
      for (final point in points)
        FleetHistoryPoint(latitude: point.latitude, longitude: point.longitude),
    ];

    final position = HistoryPlayback.positionAt(
      points: pointsWithoutTimes,
      progress: 0.5,
    );

    expect(position.latitude, 10);
    expect(position.longitude, 10);
    expect(
      HistoryPlayback.timeAt(points: pointsWithoutTimes, progress: 0.5),
      isNull,
    );
  });

  test(
    'uses the actual history duration for playback, not a fixed 1000s window',
    () {
      expect(
        HistoryPlayback.playbackDurationFor(points),
        const Duration(minutes: 20),
      );
    },
  );

  test(
    'falls back to point-count duration when timestamps are unavailable',
    () {
      final pointsWithoutTimes = [
        for (final point in points)
          FleetHistoryPoint(
            latitude: point.latitude,
            longitude: point.longitude,
          ),
      ];

      expect(
        HistoryPlayback.playbackDurationFor(pointsWithoutTimes),
        const Duration(seconds: 2),
      );
    },
  );

  test('returns null time for an empty history', () {
    expect(HistoryPlayback.timeAt(points: const [], progress: 0.5), isNull);
    expect(HistoryPlayback.playbackDurationFor(const []), Duration.zero);
  });
}
