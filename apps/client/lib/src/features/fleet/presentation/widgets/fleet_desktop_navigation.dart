import 'package:flutter/material.dart';

import 'package:client/src/features/fleet/presentation/models/fleet_workspace.dart';

class FleetDesktopNavigation extends StatelessWidget {
  const FleetDesktopNavigation({
    super.key,
    required this.workspace,
    required this.onSelectWorkspace,
    required this.onManageGeofences,
    required this.onOpenChat,
    this.onSignOut,
  });

  final FleetWorkspace workspace;
  final ValueChanged<FleetWorkspace> onSelectWorkspace;
  final VoidCallback onManageGeofences;
  final VoidCallback onOpenChat;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) => Container(
    width: 224,
    color: const Color(0xFFFCFDFC),
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          children: [
            SizedBox(
              width: 42,
              height: 42,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0xFFE6F3EF),
                  borderRadius: BorderRadius.all(Radius.circular(14)),
                ),
                child: Icon(
                  Icons.local_shipping_rounded,
                  color: Color(0xFF167D72),
                ),
              ),
            ),
            SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Fleet Live',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                  Text(
                    'FLEET OPERATIONS',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Color(0xFF77837F),
                      fontSize: 9,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: _isCompact(context) ? 12 : 20),
        const Padding(
          padding: EdgeInsets.only(left: 12, bottom: 10),
          child: Text(
            'WORKSPACE',
            style: TextStyle(
              color: Color(0xFF84908C),
              fontSize: 10,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        _NavigationItem(
          icon: Icons.map_outlined,
          label: 'Live map',
          selected: workspace == FleetWorkspace.liveMap,
          onTap: () => onSelectWorkspace(FleetWorkspace.liveMap),
          compact: _isCompact(context),
        ),
        _NavigationItem(
          icon: Icons.history,
          label: 'Playback',
          selected: workspace == FleetWorkspace.playback,
          onTap: () => onSelectWorkspace(FleetWorkspace.playback),
          compact: _isCompact(context),
        ),
        _NavigationItem(
          icon: Icons.fence_outlined,
          label: 'Geofences',
          onTap: onManageGeofences,
          compact: _isCompact(context),
        ),
        _NavigationItem(
          icon: Icons.directions_car_outlined,
          label: 'Devices',
          selected: workspace == FleetWorkspace.devices,
          onTap: () => onSelectWorkspace(FleetWorkspace.devices),
          compact: _isCompact(context),
        ),
        _NavigationItem(
          icon: Icons.people_outline,
          label: 'Users',
          selected: workspace == FleetWorkspace.users,
          onTap: () => onSelectWorkspace(FleetWorkspace.users),
          compact: _isCompact(context),
        ),
        _NavigationItem(
          icon: Icons.chat_bubble_outline,
          label: 'Chats',
          onTap: onOpenChat,
          compact: _isCompact(context),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F6F3),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Row(
            children: [
              Icon(Icons.shield_outlined, size: 18, color: Color(0xFF167D72)),
              SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Live fleet overview',
                  style: TextStyle(
                    color: Color(0xFF45534E),
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (onSignOut != null) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onSignOut,
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Sign out'),
            style: OutlinedButton.styleFrom(
              alignment: Alignment.centerLeft,
              foregroundColor: const Color(0xFF66716E),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
          ),
        ],
      ],
    ),
  );

  bool _isCompact(BuildContext context) =>
      MediaQuery.sizeOf(context).height < 700;
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final bool compact;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: compact ? 3 : 5),
    child: Material(
      color: selected ? const Color(0xFFE6F3EF) : Colors.transparent,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: compact ? 8 : 12,
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: selected
                    ? const Color(0xFF167D72)
                    : const Color(0xFF66716E),
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  color: selected
                      ? const Color(0xFF176D63)
                      : const Color(0xFF45534E),
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
