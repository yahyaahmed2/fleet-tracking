import 'package:flutter/material.dart';

import 'package:client/src/features/tracking/domain/entities/vehicle_telemetry.dart';

import 'fleet_panel.dart';

class DevicesWorkspace extends StatelessWidget {
  const DevicesWorkspace({
    super.key,
    required this.vehicles,
    required this.searchQuery,
    required this.searchController,
    required this.selectedDeviceId,
    required this.lastUpdate,
    required this.isLoadingDevices,
    required this.deviceLoadError,
    required this.onRetry,
    required this.onVehicleTap,
    required this.onSearchChanged,
    required this.onAddVehicle,
  });

  final List<VehicleTelemetry> vehicles;
  final String searchQuery;
  final TextEditingController searchController;
  final String? selectedDeviceId;
  final DateTime? lastUpdate;
  final bool isLoadingDevices;
  final String? deviceLoadError;
  final VoidCallback onRetry;
  final ValueChanged<VehicleTelemetry> onVehicleTap;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onAddVehicle;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width < 600 ? 18.0 : 36.0;

    return ColoredBox(
      color: const Color(0xFFF3F6F3),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            28,
            horizontalPadding,
            24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context, width),
              const SizedBox(height: 26),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 900),
                    child: FleetPanel(
                      vehicles: vehicles,
                      searchQuery: searchQuery,
                      searchController: searchController,
                      selectedDeviceId: selectedDeviceId,
                      lastUpdate: lastUpdate,
                      isLoadingDevices: isLoadingDevices,
                      deviceLoadError: deviceLoadError,
                      onRetry: onRetry,
                      onVehicleTap: onVehicleTap,
                      onSearchChanged: onSearchChanged,
                      onAddVehicle: onAddVehicle,
                      isWorkspace: true,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, double width) => Row(
    children: [
      Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: const Color(0xFFE6F3EF),
          borderRadius: BorderRadius.circular(15),
        ),
        child: const Icon(
          Icons.directions_car_outlined,
          color: Color(0xFF167D72),
        ),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Devices',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 3),
            const Text(
              'Fleet devices and their latest telemetry.',
              style: TextStyle(color: Color(0xFF66716E), fontSize: 13),
            ),
          ],
        ),
      ),
      if (width >= 520)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE1E8E3)),
          ),
          child: Text(
            '${vehicles.length} devices',
            style: const TextStyle(
              color: Color(0xFF596560),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      const SizedBox(width: 8),
      if (width >= 520)
        FilledButton.icon(
          onPressed: onAddVehicle,
          icon: const Icon(Icons.add),
          label: const Text('Add device'),
        )
      else
        IconButton.filled(
          tooltip: 'Add device',
          onPressed: onAddVehicle,
          icon: const Icon(Icons.add),
        ),
    ],
  );
}
