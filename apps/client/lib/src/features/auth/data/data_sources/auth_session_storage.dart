import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/auth_session.dart';

abstract interface class AuthSessionStorage {
  Future<AuthSession?> read();

  Future<void> write(AuthSession session);

  Future<void> clear();
}

class SharedPreferencesAuthSessionStorage implements AuthSessionStorage {
  static const _sessionKey = 'auth_session';

  @override
  Future<AuthSession?> read() async {
    final preferences = await SharedPreferences.getInstance();
    final storedSession = preferences.getString(_sessionKey);
    if (storedSession == null) return null;

    final value = jsonDecode(storedSession);
    if (value is! Map ||
        value['token'] is! String ||
        value['email'] is! String ||
        (value['token'] as String).isEmpty ||
        (value['email'] as String).isEmpty) {
      throw const FormatException('Saved authentication session is invalid.');
    }

    return AuthSession(
      token: value['token'] as String,
      email: value['email'] as String,
    );
  }

  @override
  Future<void> write(AuthSession session) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _sessionKey,
      jsonEncode({'token': session.token, 'email': session.email}),
    );
    if (!saved) {
      throw StateError('Could not save the authentication session.');
    }
  }

  @override
  Future<void> clear() async {
    final preferences = await SharedPreferences.getInstance();
    final removed = await preferences.remove(_sessionKey);
    if (!removed) {
      throw StateError('Could not clear the authentication session.');
    }
  }
}
