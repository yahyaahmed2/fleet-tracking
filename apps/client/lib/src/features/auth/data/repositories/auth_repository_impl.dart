import '../../domain/entities/auth_session.dart';
import '../../domain/repositories/auth_repository.dart';
import '../data_sources/auth_remote_data_source.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(this._remoteDataSource);

  final AuthRemoteDataSource _remoteDataSource;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) => _remoteDataSource.login(email: email, password: password);

  @override
  Future<AuthSession> signUp({
    required String email,
    required String password,
    String? invitationCode,
  }) => _remoteDataSource.signUp(
    email: email,
    password: password,
    invitationCode: invitationCode,
  );
}
