import 'package:client/src/core/errors/either.dart';
import 'package:client/src/core/errors/failure.dart';
import 'package:client/src/features/devices/presentation/widgets/add_device_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('accepts only a 15-digit IMEI', (tester) async {
    String? submittedImei;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AddDeviceDialog(
            addSimulatedDevice:
                ({
                  required deviceId,
                  required name,
                  required imei,
                  required startLat,
                  required startLng,
                  required endLat,
                  required endLng,
                }) async {
                  submittedImei = imei;
                  return const Left(UnknownFailure('Test response.'));
                },
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField).at(0), 'TRK-1');
    await tester.enterText(find.byType(TextFormField).at(1), 'Test vehicle');

    for (final imei in ['12345678901234', '1234567890123456']) {
      await tester.enterText(find.byType(TextFormField).at(2), imei);
      await tester.tap(find.text('Add vehicle'));
      await tester.pumpAndSettle();

      expect(find.text('IMEI must be exactly 15 digits.'), findsOneWidget);
      expect(submittedImei, isNull);
    }

    await tester.enterText(find.byType(TextFormField).at(2), '123456789012345');
    await tester.tap(find.text('Add vehicle'));
    await tester.pumpAndSettle();

    expect(submittedImei, '123456789012345');
  });
}
