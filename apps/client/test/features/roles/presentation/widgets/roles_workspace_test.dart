import 'package:client/src/features/roles/data/models/admin_role_model.dart';
import 'package:client/src/features/roles/presentation/widgets/roles_workspace.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows roles returned by the roles feature', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RolesWorkspace(
            actions: RolesWorkspaceActions(
              loadRoles: () async => const [
                AdminRoleModel(
                  id: 'admin-role',
                  name: 'admin',
                  users: ['user-id'],
                  devices: [],
                ),
              ],
              createRole: (name) async => AdminRoleModel(
                id: 'role-id',
                name: name,
                users: const [],
                devices: const [],
              ),
              loadUsers: () async => [],
              loadDevices: () async => [],
              assignUsers: (roleId, userIds) async {},
              assignDevices: (roleId, deviceIds) async {},
              deleteRole: (roleId) async {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Administrator'), findsOneWidget);
    expect(find.text('1 users · 0 devices'), findsOneWidget);
  });
}