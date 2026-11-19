import 'package:flutter/material.dart';

class MapHeader extends StatelessWidget {
  const MapHeader({
    super.key,
    required this.connectionStatus,
    required this.socketError,
    required this.vehicleCount,
    required this.socketUrl,
    this.onSignOut,
    required this.isLoadingDevices,
    required this.deviceLoadError,
  });

  final String connectionStatus;
  final String? socketError;
  final int vehicleCount;
  final String socketUrl;
  final VoidCallback? onSignOut;
  final bool isLoadingDevices;
  final String? deviceLoadError;

  @override
  Widget build(BuildContext context) {
    final connected = connectionStatus == 'Connected';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x18000000),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.local_shipping_outlined, color: Color(0xFF167D72)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'FLEET LIVE',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
                Text(
                  isLoadingDevices
                      ? 'Loading devices...'
                      : deviceLoadError != null && vehicleCount == 0
                      ? 'Device list unavailable'
                      : '$vehicleCount ${vehicleCount == 1 ? 'vehicle' : 'vehicles'} on map',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: const Color(0xFF66716E)),
                ),
              ],
            ),
          ),
          Tooltip(
            message: socketError == null
                ? socketUrl
                : '$socketUrl\n$socketError',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (socketError != null) ...[
                  const Icon(
                    Icons.error_outline,
                    size: 14,
                    color: Color(0xFF9B3027),
                  ),
                  const SizedBox(width: 4),
                ],
                Icon(
                  Icons.circle,
                  size: 9,
                  color: connected
                      ? const Color(0xFF168A5B)
                      : const Color(0xFFCC8533),
                ),
                const SizedBox(width: 6),
                Text(
                  connectionStatus,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (onSignOut != null)
            IconButton(
              tooltip: 'Sign out',
              onPressed: onSignOut,
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
    );
  }
}
