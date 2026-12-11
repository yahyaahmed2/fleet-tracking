import 'package:flutter/material.dart';

import 'package:client/src/features/admin_users/data/models/admin_user_model.dart';

class UsersWorkspace extends StatefulWidget {
  const UsersWorkspace({
    super.key,
    required this.loadUsers,
    required this.createUser,
    this.roleManagementBuilder,
  });

  final Future<List<AdminUserModel>> Function() loadUsers;
  final Future<AdminUserModel> Function({
    required String email,
    required String password,
  })
  createUser;
  final WidgetBuilder? roleManagementBuilder;

  @override
  State<UsersWorkspace> createState() => _UsersWorkspaceState();
}

class _UsersWorkspaceState extends State<UsersWorkspace> {
  late Future<List<AdminUserModel>> _usersFuture;
  String? _selectedUserId;
  _UserSection _selectedSection = _UserSection.users;

  @override
  void initState() {
    super.initState();
    _usersFuture = _loadUsers();
  }

  Future<List<AdminUserModel>> _loadUsers() => Future.sync(widget.loadUsers);

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width < 600 ? 18.0 : 36.0;

    return ColoredBox(
      color: const Color(0xFFF3F6F3),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            28,
            horizontalPadding,
            24,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (width >= 700) ...[
                SizedBox(width: 168, child: _buildSectionNavigation()),
                const SizedBox(width: 24),
              ],
              Expanded(
                child: width < 700
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildCompactSectionNavigation(),
                          const SizedBox(height: 20),
                          Expanded(child: _buildSectionContent(width)),
                        ],
                      )
                    : _buildSectionContent(width - 192),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionNavigation() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Padding(
        padding: EdgeInsets.only(left: 12, bottom: 10),
        child: Text(
          'MANAGEMENT',
          style: TextStyle(
            color: Color(0xFF84908C),
            fontSize: 10,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      _SectionNavigationItem(
        icon: Icons.people_outline,
        label: 'Users',
        selected: _selectedSection == _UserSection.users,
        onTap: () => setState(() => _selectedSection = _UserSection.users),
      ),
      _SectionNavigationItem(
        icon: Icons.shield_outlined,
        label: 'Roles',
        selected: _selectedSection == _UserSection.roles,
        onTap: () => setState(() => _selectedSection = _UserSection.roles),
      ),
    ],
  );

  Widget _buildCompactSectionNavigation() => SegmentedButton<_UserSection>(
    segments: const [
      ButtonSegment(
        value: _UserSection.users,
        icon: Icon(Icons.people_outline),
        label: Text('Users'),
      ),
      ButtonSegment(
        value: _UserSection.roles,
        icon: Icon(Icons.shield_outlined),
        label: Text('Roles'),
      ),
    ],
    selected: {_selectedSection},
    showSelectedIcon: false,
    onSelectionChanged: (selection) =>
        setState(() => _selectedSection = selection.first),
  );

  Widget _buildSectionContent(double width) => IndexedStack(
    index: _selectedSection.index,
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(context, width),
          const SizedBox(height: 26),
          Expanded(
            child: FutureBuilder<List<AdminUserModel>>(
              future: _usersFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return _buildError();
                }
                final users = snapshot.data!;
                if (users.isEmpty) {
                  return _buildMessage('No users found.');
                }
                _selectedUserId ??= users.first.id;
                return _buildUsers(users);
              },
            ),
          ),
        ],
      ),
      widget.roleManagementBuilder == null
          ? const Center(child: Text('Role management is unavailable.'))
          : widget.roleManagementBuilder!(context),
    ],
  );

  Widget _buildHeader(BuildContext context, double width) =>
      FutureBuilder<List<AdminUserModel>>(
        future: _usersFuture,
        builder: (context, snapshot) => Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: const Color(0xFFE6F3EF),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(Icons.people_outline, color: Color(0xFF167D72)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Users',
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Accounts and roles from the backend.',
                    style: TextStyle(color: Color(0xFF66716E), fontSize: 13),
                  ),
                ],
              ),
            ),
            if (width >= 520 && snapshot.hasData)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE1E8E3)),
                ),
                child: Text(
                  '${snapshot.data!.length} users',
                  style: const TextStyle(
                    color: Color(0xFF596560),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            const SizedBox(width: 8),
            if (width >= 520)
              FilledButton.icon(
                onPressed: _openCreateUserDialog,
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Add user'),
              )
            else
              IconButton.filled(
                tooltip: 'Add user',
                onPressed: _openCreateUserDialog,
                icon: const Icon(Icons.person_add_alt_1),
              ),
          ],
        ),
      );

  Future<void> _openCreateUserDialog() async {
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => _CreateUserDialog(createUser: widget.createUser),
    );
    if (!mounted || created != true) return;
    setState(() {
      _selectedUserId = null;
      _usersFuture = _loadUsers();
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('User created.')));
  }

  Widget _buildUsers(List<AdminUserModel> users) => Container(
    constraints: const BoxConstraints(maxWidth: 900),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFE3EAE5)),
    ),
    child: ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: users.length,
      separatorBuilder: (context, index) => const SizedBox(height: 4),
      itemBuilder: (context, index) {
        final user = users[index];
        final selected = user.id == _selectedUserId;
        return Material(
          color: selected ? const Color(0xFFEAF4F0) : Colors.transparent,
          borderRadius: BorderRadius.circular(15),
          child: InkWell(
            onTap: () => setState(() => _selectedUserId = user.id),
            borderRadius: BorderRadius.circular(15),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 21,
                    backgroundColor: selected
                        ? const Color(0xFFD4EAE2)
                        : const Color(0xFFF0F3F1),
                    child: const Icon(
                      Icons.person_outline,
                      color: Color(0xFF66716E),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      user.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF26332F),
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0F4F1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      user.role,
                      style: const TextStyle(
                        color: Color(0xFF596560),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _buildError() => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Access to users is forbidden, check your admin status or connection if possible.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Color(0xFF66716E)),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () {
            setState(() {
              _usersFuture = _loadUsers();
            });
          },
          icon: const Icon(Icons.refresh),
          label: const Text('Retry'),
        ),
      ],
    ),
  );

  Widget _buildMessage(String message) => Center(
    child: Text(message, style: const TextStyle(color: Color(0xFF66716E))),
  );
}

enum _UserSection { users, roles }

class _SectionNavigationItem extends StatelessWidget {
  const _SectionNavigationItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: Material(
      color: selected ? const Color(0xFFE6F3EF) : Colors.transparent,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: selected
                    ? const Color(0xFF167D72)
                    : const Color(0xFF66716E),
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  color: selected
                      ? const Color(0xFF176D63)
                      : const Color(0xFF45534E),
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _CreateUserDialog extends StatefulWidget {
  const _CreateUserDialog({required this.createUser});

  final Future<AdminUserModel> Function({
    required String email,
    required String password,
  })
  createUser;

  @override
  State<_CreateUserDialog> createState() => _CreateUserDialogState();
}

class _CreateUserDialogState extends State<_CreateUserDialog> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      await widget.createUser(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.toString());
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.length < 8 || password.length > 256) {
      return 'Password must be between 8 and 256 characters.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add user'),
    content: SizedBox(
      width: 380,
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _emailController,
              decoration: const InputDecoration(labelText: 'Email'),
              keyboardType: TextInputType.emailAddress,
              textCapitalization: TextCapitalization.none,
              validator: _validateEmail,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _passwordController,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
              validator: _validatePassword,
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _isSubmitting ? null : _submit,
        child: _isSubmitting
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Create user'),
      ),
    ],
  );
}
