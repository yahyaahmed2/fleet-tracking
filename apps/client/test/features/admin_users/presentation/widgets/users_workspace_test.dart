import 'dart:async';

import 'package:client/src/features/admin_users/data/models/admin_user_model.dart';
import 'package:client/src/features/roles/data/models/admin_role_model.dart';
import 'package:client/src/features/devices/data/models/fleet_device_model.dart';
import 'package:client/src/core/domain/entities/geo_point.dart';
import 'package:client/src/features/roles/presentation/widgets/roles_workspace.dart';
import 'package:client/src/features/admin_users/presentation/widgets/users_workspace.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows backend users and roles, and allows user selection', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UsersWorkspace(
            loadUsers: () async => [
              AdminUserModel(
                id: 'user-id-1',
                email: 'first@example.com',
                role: 'user',
                createdAt: DateTime.utc(2026, 12, 1),
              ),
              AdminUserModel(
                id: 'user-id-2',
                email: 'second@example.com',
                role: 'user',
                createdAt: DateTime.utc(2026, 12, 2),
              ),
            ],
            createUser: ({required email, required password}) async =>
                AdminUserModel(
                  id: 'user-id-3',
                  email: email,
                  role: 'user',
                  createdAt: DateTime.utc(2026, 12, 3),
                ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Users'), findsNWidgets(2));
    expect(find.text('first@example.com'), findsOneWidget);
    expect(find.text('second@example.com'), findsOneWidget);
    expect(find.text('user'), findsNWidgets(2));
    expect(find.byType(DropdownButton<String>), findsNothing);

    await tester.tap(find.text('second@example.com'));
    await tester.pump();
    final selectedUserRow = find
        .ancestor(
          of: find.text('second@example.com'),
          matching: find.byType(Material),
        )
        .first;
    expect(
      tester.widget<Material>(selectedUserRow).color,
      const Color(0xFFEAF4F0),
    );
  });

  testWidgets('switches between users and roles in the management sidebar', (
    tester,
  ) async {
    final roles = [
      const AdminRoleModel(
        id: 'admin-role',
        name: 'admin',
        users: [],
        devices: [],
      ),
      const AdminRoleModel(
        id: 'user-role',
        name: 'user',
        users: [],
        devices: [],
      ),
    ];
    final roleActions = RolesWorkspaceActions(
      loadRoles: () async => List.of(roles),
      createRole: (name) async {
        final role = AdminRoleModel(
          id: 'custom-role',
          name: name.toLowerCase(),
          users: [],
          devices: [],
        );
        roles.add(role);
        return role;
      },
      loadUsers: () async => [
        AdminUserModel(
          id: 'user-id-1',
          email: 'first@example.com',
          role: 'user',
          createdAt: DateTime.utc(2026, 12, 1),
        ),
      ],
      loadDevices: () async => [
        FleetDeviceModel(
          id: 'TRK-0001',
          name: 'Truck 0001',
          position: const GeoPoint(longitude: 31, latitude: 30),
          lastSeenAt: DateTime.utc(2026, 12, 1),
        ),
      ],
      assignUsers: (roleId, userIds) async {
        final index = roles.indexWhere((role) => role.id == roleId);
        final role = roles[index];
        roles[index] = AdminRoleModel(
          id: role.id,
          name: role.name,
          users: [...role.users, ...userIds],
          devices: role.devices,
        );
      },
      assignDevices: (roleId, deviceIds) async {
        final index = roles.indexWhere((role) => role.id == roleId);
        final role = roles[index];
        roles[index] = AdminRoleModel(
          id: role.id,
          name: role.name,
          users: role.users,
          devices: [...role.devices, ...deviceIds],
        );
      },
      deleteRole: (roleId) async {
        roles.removeWhere((role) => role.id == roleId);
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UsersWorkspace(
            loadUsers: () async => [
              AdminUserModel(
                id: 'user-id-1',
                email: 'first@example.com',
                role: 'user',
                createdAt: DateTime.utc(2026, 12, 1),
              ),
            ],
            createUser: ({required email, required password}) async =>
                AdminUserModel(
                  id: 'user-id-2',
                  email: email,
                  role: 'user',
                  createdAt: DateTime.utc(2026, 12, 2),
                ),
            roleManagementBuilder: (_) => RolesWorkspace(actions: roleActions),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('first@example.com'), findsOneWidget);
    await tester.tap(find.text('Roles'));
    await tester.pumpAndSettle();
    expect(
      find.text('Share devices with users through roles.'),
      findsOneWidget,
    );
    expect(find.text('Administrator'), findsOneWidget);
    expect(find.text('User'), findsOneWidget);

    await tester.tap(find.byTooltip('Actions for Administrator'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Assign users'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Assign'));
    await tester.pumpAndSettle();
    expect(roles.first.users, ['user-id-1']);
    expect(
      find.text(
        'Account roles updated. Users must sign in again for changes to take effect.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Add role'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Role name'),
      'Dispatcher',
    );
    await tester.tap(find.text('Create role'));
    await tester.pumpAndSettle();
    expect(find.text('Dispatcher'), findsOneWidget);

    final dispatcherActions = find.byTooltip('Actions for Dispatcher');
    await tester.ensureVisible(dispatcherActions);
    await tester.tap(dispatcherActions);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Assign users'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isTrue,
    );
    await tester.tap(find.text('Assign'));
    await tester.pumpAndSettle();
    expect(roles.last.users, ['user-id-1']);
    expect(find.text('1 users · 0 devices'), findsNWidgets(2));

    await tester.tap(dispatcherActions);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Assign devices'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isTrue,
    );
    await tester.tap(find.text('Assign'));
    await tester.pumpAndSettle();
    expect(roles.last.devices, ['TRK-0001']);
    expect(find.text('1 users · 1 devices'), findsOneWidget);

    await tester.tap(find.text('Users'));
    await tester.pumpAndSettle();
    expect(find.text('first@example.com'), findsOneWidget);
  });

  testWidgets('creates a user and refreshes the list', (tester) async {
    var users = <AdminUserModel>[];
    String? createdEmail;
    String? createdPassword;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UsersWorkspace(
            loadUsers: () async => users,
            createUser: ({required email, required password}) async {
              createdEmail = email;
              createdPassword = password;
              final user = AdminUserModel(
                id: 'user-id-1',
                email: email,
                role: 'user',
                createdAt: DateTime.utc(2026, 12, 3),
              );
              users = [user];
              return user;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add user'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create user'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'new.user@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'secure-pass-123',
    );
    await tester.tap(find.text('Create user'));
    await tester.pumpAndSettle();

    expect(createdEmail, 'new.user@example.com');
    expect(createdPassword, 'secure-pass-123');
    expect(find.text('new.user@example.com'), findsOneWidget);
    expect(find.text('User created.'), findsOneWidget);
  });

  testWidgets(
    'retry refreshes users without returning a Future from setState',
    (tester) async {
      final pendingLoads = <Completer<List<AdminUserModel>>>[];

      Future<List<AdminUserModel>> loadUsers() {
        final pendingLoad = Completer<List<AdminUserModel>>();
        pendingLoads.add(pendingLoad);
        return pendingLoad.future;
      }

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UsersWorkspace(
              loadUsers: loadUsers,
              createUser: ({required email, required password}) async =>
                  AdminUserModel(
                    id: 'user-id-1',
                    email: email,
                    role: 'user',
                    createdAt: DateTime.utc(2026, 12, 1),
                  ),
            ),
          ),
        ),
      );
      pendingLoads.first.completeError(StateError('Request failed.'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Access to users is forbidden, check your admin status or connection if possible.',
        ),
        findsOneWidget,
      );
      expect(pendingLoads, hasLength(1));

      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(pendingLoads, hasLength(2));

      pendingLoads.last.completeError(StateError('Request failed.'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(pendingLoads, hasLength(2));
    },
  );
}
