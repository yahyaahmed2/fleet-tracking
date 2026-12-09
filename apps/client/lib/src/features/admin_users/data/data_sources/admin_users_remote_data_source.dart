import 'package:dio/dio.dart';

import 'package:client/src/features/admin_users/data/models/admin_user_model.dart';

class AdminUsersRequestException implements Exception {
  const AdminUsersRequestException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AdminUsersRemoteDataSource {
  const AdminUsersRemoteDataSource({required this._dio});

  final Dio _dio;

  Future<AdminUserModel> createUser({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dio.post<Object?>(
        '/api/admin/users/add',
        data: {'email': email, 'password': password},
      );
      final body = response.data;
      if (body is! Map || !body.containsKey('data')) {
        throw const FormatException(
          'Create user response has an invalid format.',
        );
      }
      return AdminUserModel.fromJson(body['data']);
    } on DioException catch (error) {
      final body = error.response?.data;
      final message = body is Map ? body['error'] : null;
      throw AdminUsersRequestException(
        message is String
            ? message
            : 'Could not create user. Check your connection and admin access.',
      );
    }
  }

  Future<List<AdminUserModel>> fetchUsers() async {
    final response = await _dio.get<Object?>('/api/admin/users');
    final body = response.data;
    if (body is! Map || body['data'] is! List) {
      throw const FormatException('Users response has an invalid format.');
    }
    return (body['data'] as List).map(AdminUserModel.fromJson).toList();
  }
}
