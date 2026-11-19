import 'package:client/src/features/auth/domain/entities/auth_session.dart';
import 'package:client/src/features/auth/domain/repositories/auth_repository.dart';
import 'package:client/src/features/auth/presentation/pages/auth_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepository implements AuthRepository {
  String? registeredEmail;
  String? registeredPassword;
  String? registeredInvitationCode;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async => AuthSession(token: 'jwt-token', email: email);

  @override
  Future<AuthSession> signUp({
    required String email,
    required String password,
    String? invitationCode,
  }) async {
    registeredEmail = email;
    registeredPassword = password;
    registeredInvitationCode = invitationCode;
    return AuthSession(token: 'jwt-token', email: email);
  }
}

void main() {
  testWidgets(
    'sign-up sends credentials and invitation code to the repository',
    (tester) async {
      final repository = _FakeAuthRepository();
      AuthSession? authenticatedSession;
      await tester.pumpWidget(
        MaterialApp(
          home: AuthPage(
            repository: repository,
            onAuthenticated: (session) => authenticatedSession = session,
          ),
        ),
      );

      await tester.tap(find.text('New to Fleet Live? Create an account'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'driver@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'password-123');
      await tester.enterText(
        find.byType(TextFormField).at(2),
        'fleet-invite-code',
      );
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();

      expect(repository.registeredEmail, 'driver@example.com');
      expect(repository.registeredPassword, 'password-123');
      expect(repository.registeredInvitationCode, 'fleet-invite-code');
      expect(authenticatedSession?.token, 'jwt-token');
    },
  );
}
