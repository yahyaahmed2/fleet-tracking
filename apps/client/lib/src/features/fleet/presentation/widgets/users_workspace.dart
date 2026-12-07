import 'package:flutter/material.dart';

import '../../data/models/admin_user_model.dart';

class UsersWorkspace extends StatefulWidget {
  const UsersWorkspace({super.key, required this.loadUsers});

  final Future<List<AdminUserModel>> Function() loadUsers;

  @override
  State<UsersWorkspace> createState() => _UsersWorkspaceState();
}

class _UsersWorkspaceState extends State<UsersWorkspace> {
  late Future<List<AdminUserModel>> _usersFuture;
  String? _selectedUserId;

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
          child: Column(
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
        ),
      ),
    );
  }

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
          ],
        ),
      );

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
          'Could not load users. Check your connection and admin access.',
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
