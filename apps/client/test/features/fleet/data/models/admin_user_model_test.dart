import 'package:client/src/features/fleet/data/models/admin_user_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses the backend user fields and role', () {
    final user = AdminUserModel.fromJson({
      '_id': 'user-id',
      'email': 'user@example.com',
      'role': 'user',
      'createdAt': '2026-12-01T10:00:00.000Z',
    });

    expect(user.id, 'user-id');
    expect(user.email, 'user@example.com');
    expect(user.role, 'user');
    expect(user.createdAt, DateTime.utc(2026, 12, 1, 10));
  });

  test('rejects roles not supported by the backend', () {
    expect(
      () => AdminUserModel.fromJson({
        '_id': 'user-id',
        'email': 'user@example.com',
        'role': 'manager',
        'createdAt': '2026-12-01T10:00:00.000Z',
      }),
      throwsFormatException,
    );
  });
}
