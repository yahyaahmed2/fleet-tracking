import 'package:flutter/material.dart';

import 'package:client/src/features/geofences/domain/entities/fleet_geofence.dart';
import 'package:client/src/features/geofences/presentation/models/geofence_drawing_draft.dart';

abstract final class GeofenceDialogs {
  static String? _validateName(String? value) =>
      value == null || value.trim().isEmpty ? 'Enter a name' : null;

  static List<Widget> _dialogActions({
    required VoidCallback onCancel,
    required VoidCallback onSubmit,
    required String submitLabel,
  }) => [
    TextButton(onPressed: onCancel, child: const Text('Cancel')),
    FilledButton(onPressed: onSubmit, child: Text(submitLabel)),
  ];

  static void _submitForm<T>(
    BuildContext context,
    GlobalKey<FormState> formKey,
    T Function() result,
  ) {
    if (!formKey.currentState!.validate()) return;
    formKey.currentState!.save();
    Navigator.pop(context, result());
  }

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
                validator: _validateName,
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
        actions: _dialogActions(
          onCancel: () => Navigator.pop(context),
          onSubmit: () => _submitForm(
            context,
            formKey,
            () => CircleGeofenceDraft(name: name, radiusMeters: radiusMeters),
          ),
          submitLabel: 'Place on map',
        ),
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
            validator: _validateName,
            onFieldSubmitted: (_) {
              _submitForm(context, formKey, () => name);
            },
          ),
        ),
        actions: _dialogActions(
          onCancel: () => Navigator.pop(context),
          onSubmit: () => _submitForm(context, formKey, () => name),
          submitLabel: 'Save',
        ),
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
