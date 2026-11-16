import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/fleet_geofence.dart';
import '../../domain/entities/geofence_event.dart';
import '../cubit/fleet_map_cubit.dart';
import '../cubit/fleet_map_state.dart';

class GeofenceManagerSheet extends StatelessWidget {
  const GeofenceManagerSheet({
    super.key,
    required this.onDrawCircle,
    required this.onDrawPolygon,
    required this.onEdit,
    required this.onAssignDevices,
    required this.onDelete,
    required this.onRefresh,
  });

  final VoidCallback onDrawCircle;
  final VoidCallback onDrawPolygon;
  final ValueChanged<FleetGeofence> onEdit;
  final ValueChanged<FleetGeofence> onAssignDevices;
  final ValueChanged<FleetGeofence> onDelete;
  final VoidCallback onRefresh;

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<FleetMapCubit, FleetMapState>(
    builder: (context, state) => SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Geofences',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh geofences',
                    onPressed: state.isLoadingGeofences ? null : onRefresh,
                    icon: const Icon(Icons.refresh),
                  ),
                  IconButton(
                    tooltip: 'Close geofences',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              if (state.geofenceError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    state.geofenceError!,
                    style: const TextStyle(color: Color(0xFF9B3027)),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: state.isSavingGeofence ? null : onDrawCircle,
                      icon: const Icon(Icons.circle_outlined),
                      label: const Text('Draw circle'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: state.isSavingGeofence ? null : onDrawPolygon,
                      icon: const Icon(Icons.polyline),
                      label: const Text('Draw polygon'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: state.isLoadingGeofences && state.geofences.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : state.geofences.isEmpty
                    ? const Center(
                        child: Text('No geofences yet. Draw one on the map.'),
                      )
                    : ListView.separated(
                        itemCount: state.geofences.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final geofence = state.geofences[index];
                          return _GeofenceTile(
                            geofence: geofence,
                            enabled: !state.isSavingGeofence,
                            onEdit: () => onEdit(geofence),
                            onAssign: () => onAssignDevices(geofence),
                            onDelete: () => onDelete(geofence),
                            onActiveChanged: (active) => context
                                .read<FleetMapCubit>()
                                .updateGeofence(geofence, active: active),
                          );
                        },
                      ),
              ),
              if (state.recentGeofenceAlerts.isNotEmpty) ...[
                const Divider(),
                const Text(
                  'Recent alerts',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 82,
                  child: ListView(
                    children: state.recentGeofenceAlerts
                        .take(3)
                        .map(_RecentAlertTile.new)
                        .toList(),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

class _GeofenceTile extends StatelessWidget {
  const _GeofenceTile({
    required this.geofence,
    required this.enabled,
    required this.onEdit,
    required this.onAssign,
    required this.onDelete,
    required this.onActiveChanged,
  });

  final FleetGeofence geofence;
  final bool enabled;
  final VoidCallback onEdit;
  final VoidCallback onAssign;
  final VoidCallback onDelete;
  final ValueChanged<bool> onActiveChanged;

  @override
  Widget build(BuildContext context) {
    final geometry = geofence.shape == GeofenceShape.circle
        ? 'Circle · ${geofence.radiusMeters!.round()} m'
        : 'Polygon · ${geofence.vertices.length} points';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        geofence.shape == GeofenceShape.circle
            ? Icons.circle_outlined
            : Icons.polyline,
        color: geofence.active
            ? const Color(0xFF167D72)
            : const Color(0xFF66716E),
      ),
      title: Text(geofence.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('$geometry · ${geofence.deviceIds.length} devices'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Switch(
            value: geofence.active,
            onChanged: enabled ? onActiveChanged : null,
          ),
          PopupMenuButton<String>(
            enabled: enabled,
            onSelected: (action) {
              switch (action) {
                case 'edit':
                  onEdit();
                  break;
                case 'assign':
                  onAssign();
                  break;
                case 'delete':
                  onDelete();
                  break;
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'edit', child: Text('Rename')),
              PopupMenuItem(value: 'assign', child: Text('Assign devices')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecentAlertTile extends StatelessWidget {
  const _RecentAlertTile(this.event);

  final GeofenceEvent event;

  @override
  Widget build(BuildContext context) {
    final isEnter = event.transition == GeofenceTransition.enter;
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        isEnter ? Icons.login : Icons.logout,
        color: isEnter ? const Color(0xFF168A5B) : const Color(0xFFB63D32),
      ),
      title: Text('${event.geofenceName} · ${isEnter ? 'Entered' : 'Left'}'),
      subtitle: Text('${event.deviceId} · ${_formatTime(event.occurredAt)}'),
    );
  }

  static String _formatTime(DateTime time) {
    final local = time.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}
