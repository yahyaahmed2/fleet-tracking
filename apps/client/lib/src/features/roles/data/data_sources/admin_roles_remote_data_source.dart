import 'package:dio/dio.dart';

import 'package:client/src/features/roles/data/models/admin_role_model.dart';
import 'package:client/src/features/devices/data/models/fleet_device_model.dart';

class AdminRolesRequestException implements Exception {
  const AdminRolesRequestException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AdminRolesRemoteDataSource {
  const AdminRolesRemoteDataSource({required this._dio});

  final Dio _dio;

  Future<List<AdminRoleModel>> fetchRoles() => _request(() async {
    final response = await _dio.get<Object?>('/api/roles');
    final body = response.data;
    if (body is! Map) {
      throw const FormatException('Roles response has an invalid format.');
    }
    final data = body['data'];
    if (data is! Map || data['roles'] is! List) {
      throw const FormatException('Roles response has an invalid format.');
    }
    return (data['roles'] as List).map(AdminRoleModel.fromJson).toList();
  }, 'Could not load roles. Check your connection and admin access.');

  Future<AdminRoleModel> createRole(String name) => _request(() async {
    final response = await _dio.post<Object?>(
      '/api/roles',
      data: {'name': name},
    );
    final body = response.data;
    if (body is! Map) {
      throw const FormatException(
        'Create role response has an invalid format.',
      );
    }
    final data = body['data'];
    if (data is! Map || !data.containsKey('role')) {
      throw const FormatException(
        'Create role response has an invalid format.',
      );
    }
    return AdminRoleModel.fromJson(data['role']);
  }, 'Could not create role. Check your connection and admin access.');

  Future<List<FleetDeviceModel>> fetchDevices() => _request(() async {
    final response = await _dio.get<Object?>('/api/devices');
    final body = response.data;
    if (body is! Map || body['data'] is! List) {
      throw const FormatException('Devices response has an invalid format.');
    }
    return (body['data'] as List).map(FleetDeviceModel.fromJson).toList();
  }, 'Could not load devices. Check your connection and admin access.');

  Future<void> assignUsersToRole(String roleId, List<String> userIds) =>
      _request(() async {
        await _dio.post<Object?>(
          '/api/roles/assign-users',
          data: {'roleId': roleId, 'users': userIds},
        );
      }, 'Could not assign users to the role.');

  Future<void> assignDevicesToRole(String roleId, List<String> deviceIds) =>
      _request(() async {
        await _dio.post<Object?>(
          '/api/roles/assign',
          data: {'roleId': roleId, 'devices': deviceIds},
        );
      }, 'Could not assign devices to the role.');

  Future<void> deleteRole(String roleId) => _request(() async {
    await _dio.delete<Object?>('/api/roles/${Uri.encodeComponent(roleId)}');
  }, 'Could not delete role.');

  Future<T> _request<T>(
    Future<T> Function() request,
    String fallbackMessage,
  ) async {
    try {
      return await request();
    } on DioException catch (error) {
      final body = error.response?.data;
      final message = body is Map ? body['error'] : null;
      throw AdminRolesRequestException(
        message is String ? message : fallbackMessage,
      );
    }
  }
}
