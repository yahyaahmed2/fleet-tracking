import 'package:client/src/features/fleet/data/data_sources/admin_roles_remote_data_source.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads and creates roles using the API response envelope', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://tracker.test'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.path == '/api/roles' && options.method == 'GET') {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'data': {
                    'roles': [
                      {
                        '_id': 'role-id',
                        'name': 'dispatcher',
                        'users': ['user-id'],
                        'devices': ['TRK-0001'],
                      },
                    ],
                  },
                },
              ),
            );
            return;
          }
          expect(options.path, '/api/roles');
          expect(options.data, {'name': 'operator'});
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 201,
              data: {
                'data': {
                  'role': {
                    '_id': 'new-role-id',
                    'name': 'operator',
                    'users': [],
                    'devices': [],
                  },
                },
              },
            ),
          );
        },
      ),
    );
    final dataSource = AdminRolesRemoteDataSource(dio: dio);

    final roles = await dataSource.fetchRoles();
    final created = await dataSource.createRole('operator');

    expect(roles.single.users, ['user-id']);
    expect(roles.single.devices, ['TRK-0001']);
    expect(created.id, 'new-role-id');
  });

  test(
    'sends user and device assignments as arrays in request bodies',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://tracker.test'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            expect(options.method, 'POST');
            if (options.path == '/api/roles/assign-users') {
              expect(options.data, {
                'roleId': 'role-id',
                'users': ['user-id-1', 'user-id-2'],
              });
            } else {
              expect(options.path, '/api/roles/assign');
              expect(options.data, {
                'roleId': 'role-id',
                'devices': ['TRK-0001', 'TRK-0002'],
              });
            }
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {'data': <String, Object?>{}},
              ),
            );
          },
        ),
      );
      final dataSource = AdminRolesRemoteDataSource(dio: dio);

      await dataSource.assignUsersToRole('role-id', ['user-id-1', 'user-id-2']);
      await dataSource.assignDevicesToRole('role-id', ['TRK-0001', 'TRK-0002']);
    },
  );
}
