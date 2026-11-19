import 'package:client/src/features/fleet/domain/entities/geo_point.dart';
import 'package:client/src/features/fleet/domain/entities/vehicle_telemetry.dart';
import 'package:client/src/features/fleet/presentation/controllers/marker_animator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

void main() {
  test('calculates compass bearings and shortest-path rotation', () {
    expect(
      MarkerAnimator.bearingBetween(const LatLng(0, 0), const LatLng(1, 0)),
      closeTo(0, 0.001),
    );
    expect(
      MarkerAnimator.bearingBetween(const LatLng(0, 0), const LatLng(0, 1)),
      closeTo(90, 0.001),
    );
    expect(MarkerAnimator.interpolateRotation(350, 10, 0.5), 0);
  });

  testWidgets('interpolates multiple vehicle positions and bearings', (
    tester,
  ) async {
    late MarkerAnimator animator;
    await tester.pumpWidget(
      _AnimatorHost(onCreated: (value) => animator = value),
    );
    animator.seed([
      const VehicleTelemetry(
        deviceId: 'north',
        position: GeoPoint(latitude: 0, longitude: 0),
      ),
      const VehicleTelemetry(
        deviceId: 'east',
        position: GeoPoint(latitude: 0, longitude: 0),
      ),
    ]);

    animator.animateToPosition('north', const LatLng(1, 0));
    animator.animateToPosition('east', const LatLng(0, 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(animator.positions['north']!.latitude, closeTo(0.5, 0.001));
    expect(animator.positions['east']!.longitude, closeTo(0.5, 0.001));
    expect(animator.rotations['north'], closeTo(0, 0.001));
    expect(animator.rotations['east'], closeTo(45, 0.001));

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _AnimatorHost extends StatefulWidget {
  const _AnimatorHost({required this.onCreated});

  final ValueChanged<MarkerAnimator> onCreated;

  @override
  State<_AnimatorHost> createState() => _AnimatorHostState();
}

class _AnimatorHostState extends State<_AnimatorHost>
    with TickerProviderStateMixin {
  late final MarkerAnimator _animator;

  @override
  void initState() {
    super.initState();
    _animator = MarkerAnimator(vsync: this);
    widget.onCreated(_animator);
  }

  @override
  void dispose() {
    _animator.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
