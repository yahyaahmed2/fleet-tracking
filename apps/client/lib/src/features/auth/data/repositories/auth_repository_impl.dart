import 'package:dio/dio.dart';

import '../../domain/entities/auth_session.dart';
import '../../domain/entities/auth_failure.dart';
import '../../domain/repositories/auth_repository.dart';
import '../data_sources/auth_remote_data_source.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(this._remoteDataSource);

  final AuthRemoteDataSource _remoteDataSource;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) => _authenticate(
    () => _remoteDataSource.login(email: email, password: password),
  );

  @override
  Future<AuthSession> signUp({
    required String email,
    required String password,
    String? invitationCode,
  }) => _authenticate(
    () => _remoteDataSource.signUp(
      email: email,
      password: password,
      invitationCode: invitationCode,
    ),
  );

  Future<AuthSession> _authenticate(
    Future<AuthSession> Function() action,
  ) async {
    try {
      return await action();
    } on DioException catch (error) {
      final response = error.response?.data;
      final responseMessage = response is Map ? response['error'] : null;
      throw AuthFailure(
        responseMessage is String
            ? responseMessage
            : 'Could not reach the tracker service.',
      );
    } on FormatException catch (error) {
      throw AuthFailure(error.message);
    } catch (_) {
      throw const AuthFailure('Authentication failed.');
    }
  }
}
