import 'package:client/src/features/fleet/presentation/models/fleet_workspace.dart';
import 'package:client/src/features/fleet/presentation/widgets/fleet_desktop_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows workspace navigation including devices', (tester) async {
    FleetWorkspace? selectedWorkspace;
    var signedOut = false;
    var openedChat = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              FleetDesktopNavigation(
                workspace: FleetWorkspace.liveMap,
                onSelectWorkspace: (workspace) => selectedWorkspace = workspace,
                onManageGeofences: () {},
                onOpenChat: () => openedChat = true,
                onSignOut: () => signedOut = true,
              ),
              const Expanded(child: SizedBox()),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Live map'), findsOneWidget);
    expect(find.text('Playback'), findsOneWidget);
    expect(find.text('Geofences'), findsOneWidget);
    expect(find.text('Users'), findsOneWidget);
    expect(find.text('Devices'), findsOneWidget);
    expect(find.text('Chats'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.text('Devices'));
    expect(selectedWorkspace, FleetWorkspace.devices);
    await tester.tap(find.text('Users'));
    expect(selectedWorkspace, FleetWorkspace.users);
    await tester.tap(find.text('Chats'));
    expect(openedChat, isTrue);

    await tester.tap(find.text('Sign out'));

    expect(signedOut, isTrue);
  });
}
