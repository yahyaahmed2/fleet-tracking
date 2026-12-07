class AdminUserModel {
  const AdminUserModel({
    required this.id,
    required this.email,
    required this.role,
    required this.createdAt,
  });

  factory AdminUserModel.fromJson(Object? value) {
    if (value is! Map) {
      throw const FormatException('User entry must be an object.');
    }
    final json = Map<String, dynamic>.from(value);
    final id = json['_id'];
    final email = json['email'];
    final role = json['role'];
    final createdAtValue = json['createdAt'];
    final createdAt = createdAtValue is String
        ? DateTime.tryParse(createdAtValue)
        : null;

    if (id is! String ||
        email is! String ||
        role is! String ||
        !const ['user', 'admin'].contains(role) ||
        createdAt == null) {
      throw const FormatException('User entry has invalid fields.');
    }

    return AdminUserModel(
      id: id,
      email: email,
      role: role,
      createdAt: createdAt,
    );
  }

  final String id;
  final String email;
  final String role;
  final DateTime createdAt;
}
