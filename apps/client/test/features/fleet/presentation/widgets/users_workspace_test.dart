import 'dart:async';

import 'package:client/src/features/fleet/data/models/admin_user_model.dart';
import 'package:client/src/features/fleet/presentation/widgets/users_workspace.dart';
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

    expect(find.text('Users'), findsOneWidget);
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
          'Could not load users. Check your connection and admin access.',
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
