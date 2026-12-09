class AdminRoleModel {
  const AdminRoleModel({
    required this.id,
    required this.name,
    required this.users,
    required this.devices,
  });

  factory AdminRoleModel.fromJson(Object? value) {
    if (value is! Map) {
      throw const FormatException('Role entry must be an object.');
    }
    final json = Map<String, dynamic>.from(value);
    final id = json['_id'];
    final name = json['name'];
    final users = _readIds(json['users'] ?? const [], 'users');
    final devices = _readIds(json['devices'] ?? const [], 'devices');
    if (id is! String || name is! String) {
      throw const FormatException('Role entry has invalid fields.');
    }
    return AdminRoleModel(
      id: id,
      name: name,
      users: users,
      devices: devices,
    );
  }

  static List<String> _readIds(Object? value, String field) {
    if (value is! List || value.any((item) => item is! String)) {
      throw FormatException('Role $field must be an array of IDs.');
    }
    return value.cast<String>();
  }

  final String id;
  final String name;
  final List<String> users;
  final List<String> devices;
}
