import 'package:flutter/material.dart';

import 'package:client/src/features/geofences/presentation/models/geofence_drawing_draft.dart';

class GeofenceDrawingToolbar extends StatelessWidget {
  const GeofenceDrawingToolbar({
    super.key,
    required this.mode,
    required this.polygonPointCount,
    required this.onUndo,
    required this.onCancel,
    required this.onFinish,
  });

  final GeofenceDrawingMode mode;
  final int polygonPointCount;
  final VoidCallback? onUndo;
  final VoidCallback onCancel;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) => Material(
    elevation: 4,
    borderRadius: BorderRadius.circular(16),
    color: Colors.white,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            mode == GeofenceDrawingMode.circle
                ? 'Tap map to place circle'
                : 'Tap map to add polygon points ($polygonPointCount)',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (mode == GeofenceDrawingMode.polygon) ...[
            IconButton(
              tooltip: 'Undo last point',
              onPressed: onUndo,
              icon: const Icon(Icons.undo),
            ),
            TextButton(
              onPressed: polygonPointCount >= 3 ? onFinish : null,
              child: const Text('Save'),
            ),
          ],
          IconButton(
            tooltip: 'Cancel drawing',
            onPressed: onCancel,
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    ),
  );
}
