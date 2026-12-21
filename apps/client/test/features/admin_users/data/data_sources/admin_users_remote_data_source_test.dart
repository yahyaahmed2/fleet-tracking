import 'package:client/src/features/admin_users/data/data_sources/admin_users_remote_data_source.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('creates a user through the admin endpoint', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://tracker.test'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          expect(options.path, '/api/admin/users/add');
          expect(options.data, {
            'email': 'new.user@example.com',
            'password': 'secure-pass-123',
          });
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 201,
              data: {
                'data': {
                  '_id': 'user-id-1',
                  'email': 'new.user@example.com',
                  'role': 'user',
                  'createdAt': '2026-12-03T00:00:00.000Z',
                },
              },
            ),
          );
        },
      ),
    );
    final dataSource = AdminUsersRemoteDataSource(dio: dio);

    final user = await dataSource.createUser(
      email: 'new.user@example.com',
      password: 'secure-pass-123',
    );

    expect(user.id, 'user-id-1');
    expect(user.email, 'new.user@example.com');
    expect(user.role, 'user');
  });

  test('loads users with custom role names', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://tracker.test'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          expect(options.path, '/api/admin/users');
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: {
                'data': [
                  {
                    '_id': 'user-id-1',
                    'email': 'custom.role@example.com',
                    'role': 'login',
                    'createdAt': '2026-12-03T00:00:00.000Z',
                  },
                ],
              },
            ),
          );
        },
      ),
    );
    final dataSource = AdminUsersRemoteDataSource(dio: dio);

    final users = await dataSource.fetchUsers();

    expect(users, hasLength(1));
    expect(users.single.role, 'login');
  });

  test('surfaces server errors when creating a user', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://tracker.test'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.reject(
            DioException(
              requestOptions: options,
              response: Response(
                requestOptions: options,
                statusCode: 409,
                data: {'error': 'An account with this email already exists.'},
              ),
            ),
          );
        },
      ),
    );
    final dataSource = AdminUsersRemoteDataSource(dio: dio);

    await expectLater(
      dataSource.createUser(
        email: 'existing@example.com',
        password: 'secure-pass-123',
      ),
      throwsA(
        isA<AdminUsersRequestException>().having(
          (error) => error.message,
          'message',
          'An account with this email already exists.',
        ),
      ),
    );
  });
}
