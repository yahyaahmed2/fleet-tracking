import 'package:flutter/material.dart';

import 'package:client/src/features/tracking/domain/entities/vehicle_telemetry.dart';

class FleetPanel extends StatelessWidget {
  const FleetPanel({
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
    this.isSidebar = false,
    this.isWorkspace = false,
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
  final bool isSidebar;
  final bool isWorkspace;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final updateLabel = isLoadingDevices
        ? 'Loading devices...'
        : lastUpdate == null
        ? 'Waiting for telemetry'
        : 'Updated ${_timeAgo(lastUpdate!)}';
    return Container(
      width: isSidebar || isWorkspace
          ? double.infinity
          : screenWidth > 680
          ? 460
          : screenWidth - 24,
      height: isSidebar || isWorkspace ? null : 236,
      margin: isSidebar || isWorkspace
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: isSidebar
          ? const EdgeInsets.only(top: 14)
          : isWorkspace
          ? const EdgeInsets.all(14)
          : const EdgeInsets.fromLTRB(16, 12, 16, 10),
      decoration: isSidebar
          ? null
          : isWorkspace
          ? BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE3EAE5)),
            )
          : BoxDecoration(
              color: const Color(0xFFF9FAF7).withValues(alpha: 0.97),
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x20000000),
                  blurRadius: 18,
                  offset: Offset(0, -3),
                ),
              ],
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isWorkspace)
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                updateLabel,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: const Color(0xFF66716E)),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: Text(
                    isSidebar ? 'Devices' : 'Vehicles',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Add vehicle',
                  onPressed: onAddVehicle,
                  icon: const Icon(Icons.add_circle_outline),
                ),
                if (!isSidebar)
                  Text(
                    updateLabel,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: const Color(0xFF66716E)),
                  ),
              ],
            ),
          if (isSidebar)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                updateLabel,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: const Color(0xFF66716E)),
              ),
            ),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: TextField(
              controller: searchController,
              onChanged: onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search name or device ID',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: searchQuery.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          searchController.clear();
                          onSearchChanged('');
                        },
                        icon: const Icon(Icons.close, size: 18),
                      ),
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFDCE2DE)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFDCE2DE)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(child: _buildVehicleContent(context)),
        ],
      ),
    );
  }

  Widget _buildVehicleContent(BuildContext context) {
    if (vehicles.isEmpty && isLoadingDevices) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            SizedBox(height: 10),
            Text('Loading devices...'),
          ],
        ),
      );
    }

    if (vehicles.isEmpty && deviceLoadError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              deviceLoadError!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF8A382E)),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (vehicles.isEmpty) {
      return Center(
        child: Text(
          searchQuery.trim().isEmpty
              ? 'No devices available'
              : 'No matching vehicles',
          style: const TextStyle(color: Color(0xFF66716E)),
        ),
      );
    }

    return ListView.separated(
      itemCount: vehicles.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final vehicle = vehicles[index];
        final selected = vehicle.deviceId == selectedDeviceId;
        final details = <String>[];
        if (vehicle.speed != null) {
          details.add('${vehicle.speed!.toStringAsFixed(0)} km/h');
        }
        if (vehicle.battery != null) {
          details.add('${vehicle.battery}% battery');
        }
        if (details.isEmpty) {
          details.add('Last seen ${_timeAgo(vehicle.lastSeenAt)}');
        }
        return Material(
          type: MaterialType.transparency,
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            selected: selected,
            selectedTileColor: const Color(0xFFE7F2EE),
            leading: Icon(
              Icons.local_shipping,
              color: vehicle.ignition == null
                  ? const Color(0xFF66716E)
                  : vehicle.ignition!
                  ? const Color(0xFF167D72)
                  : const Color(0xFFB9742D),
            ),
            title: Text(
              vehicle.name ?? vehicle.deviceId,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${vehicle.deviceId} | ${details.join(' | ')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_right, size: 20),
            onTap: () => onVehicleTap(vehicle),
          ),
        );
      },
    );
  }

  static String _timeAgo(DateTime? time) {
    if (time == null) return 'time unavailable';
    final seconds = DateTime.now().difference(time).inSeconds;
    if (seconds < 5) return 'just now';
    if (seconds < 60) return '${seconds}s ago';
    return '${seconds ~/ 60}m ago';
  }
}
