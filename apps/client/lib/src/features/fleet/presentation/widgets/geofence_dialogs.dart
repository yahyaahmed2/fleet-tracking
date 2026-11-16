import 'package:flutter/material.dart';

import '../../domain/entities/fleet_geofence.dart';

class CircleGeofenceDraft {
  const CircleGeofenceDraft({required this.name, required this.radiusMeters});

  final String name;
  final double radiusMeters;
}

abstract final class GeofenceDialogs {
  static Future<CircleGeofenceDraft?> showCircleDetails(
    BuildContext context, {
    String initialName = '',
    double initialRadiusMeters = 500,
  }) {
    final formKey = GlobalKey<FormState>();
    var name = initialName;
    var radiusMeters = initialRadiusMeters;
    return showDialog<CircleGeofenceDraft>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New circle geofence'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: initialName,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Name'),
                onSaved: (value) => name = value!.trim(),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a name'
                    : null,
              ),
              TextFormField(
                initialValue: initialRadiusMeters.toStringAsFixed(0),
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Radius in meters',
                ),
                onSaved: (value) => radiusMeters = double.parse(value!),
                validator: (value) {
                  final radius = double.tryParse(value ?? '');
                  return radius == null || !radius.isFinite || radius <= 0
                      ? 'Enter a positive radius'
                      : null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              formKey.currentState!.save();
              Navigator.pop(
                context,
                CircleGeofenceDraft(name: name, radiusMeters: radiusMeters),
              );
            },
            child: const Text('Place on map'),
          ),
        ],
      ),
    );
  }

  static Future<String?> showName(
    BuildContext context, {
    required String title,
    String initialValue = '',
  }) {
    final formKey = GlobalKey<FormState>();
    var name = initialValue;
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Form(
          key: formKey,
          child: TextFormField(
            initialValue: initialValue,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Name'),
            onSaved: (value) => name = value!.trim(),
            validator: (value) =>
                value == null || value.trim().isEmpty ? 'Enter a name' : null,
            onFieldSubmitted: (_) {
              if (formKey.currentState!.validate()) {
                formKey.currentState!.save();
                Navigator.pop(context, name);
              }
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              formKey.currentState!.save();
              Navigator.pop(context, name);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  static Future<Set<String>?> assignDevices(
    BuildContext context, {
    required String geofenceName,
    required Set<String> initialDeviceIds,
    required List<String> availableDeviceIds,
  }) {
    final selected = Set<String>.of(initialDeviceIds);
    return showDialog<Set<String>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Assign devices · $geofenceName'),
          content: SizedBox(
            width: 360,
            height: 320,
            child: availableDeviceIds.isEmpty
                ? const Center(child: Text('No devices are available.'))
                : ListView(
                    children: availableDeviceIds
                        .map(
                          (deviceId) => CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: selected.contains(deviceId),
                            title: Text(deviceId),
                            onChanged: (checked) {
                              setDialogState(() {
                                if (checked ?? false) {
                                  selected.add(deviceId);
                                } else {
                                  selected.remove(deviceId);
                                }
                              });
                            },
                          ),
                        )
                        .toList(),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, selected),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  static Future<bool> confirmDelete(
    BuildContext context,
    FleetGeofence geofence,
  ) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Delete geofence?'),
          content: Text('Delete "${geofence.name}" and its current state?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      ) ??
      false;
}
