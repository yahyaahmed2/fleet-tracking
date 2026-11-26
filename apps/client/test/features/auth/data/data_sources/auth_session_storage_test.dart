import 'package:client/src/features/auth/data/data_sources/auth_session_storage.dart';
import 'package:client/src/features/auth/domain/entities/auth_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('persists and restores an authenticated session', () async {
    final storage = SharedPreferencesAuthSessionStorage();
    const session = AuthSession(
      token: 'jwt-token',
      email: 'driver@example.com',
    );

    await storage.write(session);
    final restored = await storage.read();

    expect(restored?.token, session.token);
    expect(restored?.email, session.email);
  });

  test('clears the persisted session on sign out', () async {
    final storage = SharedPreferencesAuthSessionStorage();
    await storage.write(
      const AuthSession(token: 'jwt-token', email: 'driver@example.com'),
    );

    await storage.clear();

    expect(await storage.read(), isNull);
  });

  test('rejects malformed saved session data', () async {
    SharedPreferences.setMockInitialValues({'auth_session': '{}'});

    expect(SharedPreferencesAuthSessionStorage().read(), throwsFormatException);
  });
}
