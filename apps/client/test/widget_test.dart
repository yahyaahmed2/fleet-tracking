import 'package:client/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the live fleet map and waiting state', (tester) async {
    await tester.pumpWidget(const FleetMapApp());

    expect(find.text('FLEET LIVE'), findsOneWidget);
    expect(find.text('Waiting for telemetry'), findsOneWidget);
    expect(
      find.text('Connect the simulator to see live vehicles'),
      findsOneWidget,
    );
  });
}
