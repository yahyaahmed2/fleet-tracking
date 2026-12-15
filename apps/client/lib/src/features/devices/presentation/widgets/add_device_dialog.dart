import 'package:flutter/material.dart';

import 'package:client/src/core/errors/either.dart';
import 'package:client/src/core/errors/failure.dart';

class AddDeviceDialog extends StatefulWidget {
  const AddDeviceDialog({super.key, required this.addSimulatedDevice});

  final Future<Either<Failure, void>> Function({
    required String deviceId,
    required String name,
    required String imei,
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  })
  addSimulatedDevice;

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
    final result = await widget.addSimulatedDevice(
      deviceId: _idController.text.trim(),
      name: _nameController.text.trim(),
      imei: _imeiController.text.trim(),
      startLat: double.parse(_startLatController.text),
      startLng: double.parse(_startLngController.text),
      endLat: double.parse(_endLatController.text),
      endLng: double.parse(_endLngController.text),
    );
    if (!mounted) return;
    result.fold(
      (failure) => setState(() {
        _error = failure.message;
        _isSubmitting = false;
      }),
      (_) => Navigator.of(context).pop(true),
    );
  }

  String? _required(String? value, String label) =>
      value == null || value.trim().isEmpty ? '$label is required.' : null;

  String? _imei(String? value) {
    final requiredError = _required(value, 'IMEI');
    if (requiredError != null) return requiredError;
    return RegExp(r'^\d{15}$').hasMatch(value!.trim())
        ? null
        : 'IMEI must be exactly 15 digits.';
  }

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
                validator: _imei,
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
