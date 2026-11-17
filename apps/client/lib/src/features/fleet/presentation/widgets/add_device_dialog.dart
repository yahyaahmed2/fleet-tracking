import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/failures/tracker_request_failure.dart';
import '../cubit/fleet_map_cubit.dart';

class AddDeviceDialog extends StatefulWidget {
  const AddDeviceDialog({super.key});

  @override
  State<AddDeviceDialog> createState() => _AddDeviceDialogState();
}

class _AddDeviceDialogState extends State<AddDeviceDialog> {
  final _formKey = GlobalKey<FormState>();
  final _idController = TextEditingController();
  final _nameController = TextEditingController();
  final _imeiController = TextEditingController();
  final _startLatController = TextEditingController(text: '30.0444');
  final _startLngController = TextEditingController(text: '31.2357');
  final _endLatController = TextEditingController(text: '30.0600');
  final _endLngController = TextEditingController(text: '31.2500');
  bool _isSubmitting = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in [
      _idController,
      _nameController,
      _imeiController,
      _startLatController,
      _startLngController,
      _endLatController,
      _endLngController,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) return;
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      await context.read<FleetMapCubit>().addSimulatedDevice(
        deviceId: _idController.text.trim(),
        name: _nameController.text.trim(),
        imei: _imeiController.text.trim(),
        startLat: double.parse(_startLatController.text),
        startLng: double.parse(_startLngController.text),
        endLat: double.parse(_endLatController.text),
        endLng: double.parse(_endLngController.text),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on TrackerRequestFailure catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _isSubmitting = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Could not add the vehicle: $error';
          _isSubmitting = false;
        });
      }
    }
  }

  String? _required(String? value, String label) =>
      value == null || value.trim().isEmpty ? '$label is required.' : null;

  String? _coordinate(String? value, String label, double min, double max) {
    final requiredError = _required(value, label);
    if (requiredError != null) return requiredError;
    final number = double.tryParse(value!.trim());
    if (number == null || !number.isFinite || number < min || number > max) {
      return 'Enter a value from $min to $max.';
    }
    return null;
  }

  Widget _coordinateField(
    TextEditingController controller,
    String label,
    double min,
    double max,
  ) => TextFormField(
    controller: controller,
    decoration: InputDecoration(labelText: label),
    keyboardType: const TextInputType.numberWithOptions(
      decimal: true,
      signed: true,
    ),
    validator: (value) => _coordinate(value, label, min, max),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add simulated vehicle'),
    content: SizedBox(
      width: 420,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _idController,
                decoration: const InputDecoration(
                  labelText: 'Vehicle ID (e.g. TRK-0006)',
                ),
                validator: (value) => _required(value, 'Vehicle ID'),
                textCapitalization: TextCapitalization.characters,
              ),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Vehicle name'),
                validator: (value) => _required(value, 'Vehicle name'),
              ),
              TextFormField(
                controller: _imeiController,
                decoration: const InputDecoration(labelText: 'IMEI'),
                validator: (value) => _required(value, 'IMEI'),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Start location',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _coordinateField(
                      _startLatController,
                      'Latitude',
                      -90,
                      90,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _coordinateField(
                      _startLngController,
                      'Longitude',
                      -180,
                      180,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'End location',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _coordinateField(
                      _endLatController,
                      'Latitude',
                      -90,
                      90,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _coordinateField(
                      _endLngController,
                      'Longitude',
                      -180,
                      180,
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _isSubmitting ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton.icon(
        onPressed: _isSubmitting ? null : _submit,
        icon: _isSubmitting
            ? const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.play_arrow),
        label: Text(_isSubmitting ? 'Starting…' : 'Add vehicle'),
      ),
    ],
  );
}
