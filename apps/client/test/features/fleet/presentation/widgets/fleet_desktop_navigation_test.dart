import 'package:client/src/features/fleet/domain/entities/geo_point.dart';
import 'package:client/src/features/fleet/domain/entities/vehicle_telemetry.dart';
import 'package:client/src/features/fleet/presentation/models/fleet_workspace.dart';
import 'package:client/src/features/fleet/presentation/widgets/fleet_desktop_navigation.dart';
import 'package:client/src/features/fleet/presentation/widgets/fleet_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the searchable device list below workspace navigation', (
    tester,
  ) async {
    VehicleTelemetry? selectedVehicle;
    FleetWorkspace? selectedWorkspace;
    var signedOut = false;
    final vehicle = VehicleTelemetry(
      deviceId: 'TRK-0001',
      name: 'Truck 0001',
      position: const GeoPoint(latitude: 30, longitude: 31),
      speed: 45,
      battery: 91,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              FleetDesktopNavigation(
                workspace: FleetWorkspace.liveMap,
                onSelectWorkspace: (workspace) =>
                    selectedWorkspace = workspace,
                onManageGeofences: () {},
                onSignOut: () => signedOut = true,
                devicesPanel: FleetPanel(
                  vehicles: [vehicle],
                  searchQuery: '',
                  searchController: TextEditingController(),
                  selectedDeviceId: null,
                  lastUpdate: DateTime.now(),
                  isLoadingDevices: false,
                  deviceLoadError: null,
                  onRetry: () {},
                  onVehicleTap: (value) => selectedVehicle = value,
                  onSearchChanged: (_) {},
                  onAddVehicle: () {},
                  isSidebar: true,
                ),
              ),
              const Expanded(child: SizedBox()),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Live map'), findsOneWidget);
    expect(find.text('Playback'), findsOneWidget);
    expect(find.text('Geofences'), findsOneWidget);
    expect(find.text('Users'), findsOneWidget);
    expect(find.text('Devices'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Truck 0001'), findsOneWidget);

    await tester.tap(find.text('Truck 0001'));

    expect(selectedVehicle, vehicle);

    await tester.tap(find.text('Users'));
    expect(selectedWorkspace, FleetWorkspace.users);

    await tester.tap(find.text('Sign out'));

    expect(signedOut, isTrue);
  });
}
