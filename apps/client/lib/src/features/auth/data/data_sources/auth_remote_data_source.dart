import 'package:dio/dio.dart';

import '../../domain/entities/auth_session.dart';

class AuthRemoteDataSource {
  const AuthRemoteDataSource({required this._dio});

  final Dio _dio;

  Future<AuthSession> login({
    required String email,
    required String password,
  }) => _authenticate('/api/auth/login', email, password);

  Future<AuthSession> signUp({
    required String email,
    required String password,
    String? invitationCode,
  }) => _authenticate(
    '/api/auth/signup',
    email,
    password,
    invitationCode: invitationCode,
  );

  Future<AuthSession> _authenticate(
    String path,
    String email,
    String password, {
    String? invitationCode,
  }) async {
    final response = await _dio.post<Object?>(
      path,
      data: {
        'email': email,
        'password': password,
        if (invitationCode != null && invitationCode.isNotEmpty)
          'invitationCode': invitationCode,
      },
    );
    final body = response.data;
    if (body is! Map ||
        body['token'] is! String ||
        body['user'] is! Map ||
        body['user']['email'] is! String) {
      throw const FormatException(
        'Authentication response has an invalid format.',
      );
    }
    return AuthSession(
      token: body['token'] as String,
      email: body['user']['email'] as String,
    );
  }
}
