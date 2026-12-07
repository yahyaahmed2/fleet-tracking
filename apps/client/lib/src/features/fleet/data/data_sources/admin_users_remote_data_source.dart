import 'package:dio/dio.dart';

import '../models/admin_user_model.dart';

class AdminUsersRemoteDataSource {
  const AdminUsersRemoteDataSource({required this._dio});

  final Dio _dio;

  Future<List<AdminUserModel>> fetchUsers() async {
    final response = await _dio.get<Object?>('/api/admin/users');
    final body = response.data;
    if (body is! Map || body['data'] is! List) {
      throw const FormatException('Users response has an invalid format.');
    }
    return (body['data'] as List).map(AdminUserModel.fromJson).toList();
  }
}
