import 'package:flutter/material.dart';

import 'package:client/src/features/roles/data/models/admin_role_model.dart';
import 'package:client/src/features/admin_users/data/models/admin_user_model.dart';
import 'package:client/src/features/devices/data/models/fleet_device_model.dart';

class RolesWorkspaceActions {
  const RolesWorkspaceActions({
    required this.loadRoles,
    required this.createRole,
    required this.loadUsers,
    required this.loadDevices,
    required this.assignUsers,
    required this.assignDevices,
    required this.deleteRole,
  });

  final Future<List<AdminRoleModel>> Function() loadRoles;
  final Future<AdminRoleModel> Function(String name) createRole;
  final Future<List<AdminUserModel>> Function() loadUsers;
  final Future<List<FleetDeviceModel>> Function() loadDevices;
  final Future<void> Function(String roleId, List<String> userIds) assignUsers;
  final Future<void> Function(String roleId, List<String> deviceIds)
  assignDevices;
  final Future<void> Function(String roleId) deleteRole;
}

class RolesWorkspace extends StatefulWidget {
  const RolesWorkspace({super.key, required this.actions});

  final RolesWorkspaceActions actions;

  @override
  State<RolesWorkspace> createState() => _RolesWorkspaceState();
}

class _RolesWorkspaceState extends State<RolesWorkspace> {
  late Future<List<AdminRoleModel>> _rolesFuture;
  bool _isWorking = false;

  @override
  void initState() {
    super.initState();
    _rolesFuture = widget.actions.loadRoles();
  }

  void _reload() => setState(() {
    _rolesFuture = widget.actions.loadRoles();
  });

  Future<void> _addRole() async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => const _AddRoleDialog(),
    );
    if (!mounted || name == null) return;
    await _runAction('Role created.', () async {
      await widget.actions.createRole(name);
      return true;
    });
  }

  Future<void> _assignUsers(AdminRoleModel role) async {
    final successMessage = role.name == 'admin' || role.name == 'user'
        ? 'Account roles updated. Users must sign in again for changes to take effect.'
        : 'Users added to role.';
    await _runAction(successMessage, () async {
      final users = await widget.actions.loadUsers();
      final options = users
          .where((user) => !role.users.contains(user.id))
          .map(
            (user) => _AssignmentOption(
              id: user.id,
              title: user.email,
              subtitle: user.id,
            ),
          )
          .toList();
      if (options.isEmpty) {
        _showMessage('No unassigned users available.');
        return false;
      }
      final selected = await _chooseAssignments(
        title: 'Add users to ${_roleLabel(role.name)}',
        options: options,
      );
      if (selected == null || selected.isEmpty) return false;
      await widget.actions.assignUsers(role.id, selected);
      return true;
    });
  }

  Future<void> _assignDevices(AdminRoleModel role) async {
    await _runAction('Devices added to role.', () async {
      final devices = await widget.actions.loadDevices();
      final options = devices
          .where((device) => !role.devices.contains(device.id))
          .map(
            (device) => _AssignmentOption(
              id: device.id,
              title: device.name,
              subtitle: device.id,
            ),
          )
          .toList();
      if (options.isEmpty) {
        _showMessage('No unassigned devices available.');
        return false;
      }
      final selected = await _chooseAssignments(
        title: 'Add devices to ${_roleLabel(role.name)}',
        options: options,
      );
      if (selected == null || selected.isEmpty) return false;
      await widget.actions.assignDevices(role.id, selected);
      return true;
    });
  }

  Future<List<String>?> _chooseAssignments({
    required String title,
    required List<_AssignmentOption> options,
  }) => showDialog<List<String>>(
    context: context,
    builder: (context) {
      final selected = <String>{};
      return StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 420,
            height: 360,
            child: ListView.builder(
              itemCount: options.length,
              itemBuilder: (context, index) {
                final option = options[index];
                return CheckboxListTile(
                  value: selected.contains(option.id),
                  title: Text(option.title),
                  subtitle: Text(option.subtitle),
                  onChanged: (checked) {
                    setDialogState(() {
                      if (checked == true) {
                        selected.add(option.id);
                      } else {
                        selected.remove(option.id);
                      }
                    });
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(selected.toList()),
              child: const Text('Assign'),
            ),
          ],
        ),
      );
    },
  );

  Future<void> _deleteRole(AdminRoleModel role) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete role?'),
        content: Text('Delete ${_roleLabel(role.name)} and its assignments?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _runAction('Role deleted.', () async {
      await widget.actions.deleteRole(role.id);
      return true;
    });
  }

  Future<void> _runAction(
    String successMessage,
    Future<bool> Function() action,
  ) async {
    if (_isWorking) return;
    setState(() => _isWorking = true);
    try {
      if (!await action() || !mounted) return;
      _reload();
      _showMessage(successMessage);
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: const Color(0xFFE6F3EF),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(
                Icons.shield_outlined,
                color: Color(0xFF167D72),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Roles',
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Share devices with users through roles.',
                    style: TextStyle(color: Color(0xFF66716E), fontSize: 13),
                  ),
                ],
              ),
            ),
            if (width >= 520)
              FilledButton.icon(
                onPressed: _isWorking ? null : _addRole,
                icon: const Icon(Icons.add),
                label: const Text('Add role'),
              )
            else
              IconButton.filled(
                tooltip: 'Add role',
                onPressed: _isWorking ? null : _addRole,
                icon: const Icon(Icons.add),
              ),
          ],
        ),
        const SizedBox(height: 26),
        Expanded(
          child: FutureBuilder<List<AdminRoleModel>>(
            future: _rolesFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        snapshot.error.toString(),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _reload,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                );
              }
              final roles = snapshot.data!;
              if (roles.isEmpty) {
                return const Center(child: Text('No roles found.'));
              }
              return Container(
                constraints: const BoxConstraints(maxWidth: 900),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE3EAE5)),
                ),
                child: ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: roles.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 4),
                  itemBuilder: (context, index) => _buildRole(roles[index]),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRole(AdminRoleModel role) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: const Color(0xFFF9FBF9),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      children: [
        CircleAvatar(
          backgroundColor: const Color(0xFFEAF4F0),
          child: Icon(
            role.name == 'admin'
                ? Icons.admin_panel_settings_outlined
                : Icons.shield_outlined,
            color: const Color(0xFF167D72),
            size: 20,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _roleLabel(role.name),
                style: const TextStyle(
                  color: Color(0xFF26332F),
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${role.users.length} users · ${role.devices.length} devices',
                style: const TextStyle(color: Color(0xFF66716E), fontSize: 12),
              ),
            ],
          ),
        ),
        PopupMenuButton<_RoleAction>(
          tooltip: 'Actions for ${_roleLabel(role.name)}',
          enabled: !_isWorking,
          onSelected: (action) {
            switch (action) {
              case _RoleAction.users:
                _assignUsers(role);
              case _RoleAction.devices:
                _assignDevices(role);
              case _RoleAction.delete:
                _deleteRole(role);
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: _RoleAction.users,
              child: Text('Assign users'),
            ),
            const PopupMenuItem(
              value: _RoleAction.devices,
              child: Text('Assign devices'),
            ),
            if (!_isSystemRole(role))
              const PopupMenuItem(
                value: _RoleAction.delete,
                child: Text('Delete role'),
              ),
          ],
        ),
      ],
    ),
  );

  bool _isSystemRole(AdminRoleModel role) =>
      role.name == 'admin' || role.name == 'user';

  String _roleLabel(String name) {
    if (name == 'admin') return 'Administrator';
    if (name == 'user') return 'User';
    if (name.isEmpty) return name;
    return name[0].toUpperCase() + name.substring(1);
  }
}

enum _RoleAction { users, devices, delete }

class _AssignmentOption {
  const _AssignmentOption({
    required this.id,
    required this.title,
    required this.subtitle,
  });

  final String id;
  final String title;
  final String subtitle;
}

class _AddRoleDialog extends StatefulWidget {
  const _AddRoleDialog();

  @override
  State<_AddRoleDialog> createState() => _AddRoleDialogState();
}

class _AddRoleDialogState extends State<_AddRoleDialog> {
  final _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add role'),
    content: SizedBox(
      width: 380,
      child: TextField(
        controller: _nameController,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Role name'),
        textCapitalization: TextCapitalization.words,
        onSubmitted: (_) => _submit(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Create role')),
    ],
  );
}
