import 'package:flutter/material.dart';
import 'package:lost_and_found/app_routes.dart';
import 'package:lost_and_found/main.dart';
import 'package:lost_and_found/model/user.dart';
import 'package:lost_and_found/pages/settings.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:lost_and_found/widgets/common_widgets.dart';

class ManageUsersPage extends StatefulWidget {
  const ManageUsersPage({super.key});

  @override
  State<ManageUsersPage> createState() => _ManageUsersPageState();
}

class _ManageUsersPageState extends State<ManageUsersPage> {
  List<UserProfile> _users = [];
  bool _isLoading = true;
  bool _hasLoaded = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    final isInitialLoad = !_hasLoaded;
    if (isInitialLoad && mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final users = await UserService.getAllUsers();
      if (!mounted) return;
      setState(() {
        _users = users
            .where((user) => user.id != UserService.currentUser?.id)
            .toList();
        _hasLoaded = true;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showMessage('Could not load users: $error');
    }
  }

  List<UserProfile> get _filteredUsers {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return _users;

    return _users.where((user) {
      return user.username.toLowerCase().contains(query) ||
          user.contact.toLowerCase().contains(query);
    }).toList();
  }

  Future<void> _setSuspended(UserProfile user, bool suspended) async {
    if (user.id == UserService.currentUser?.id) return;

    final confirmed = await showAppConfirmationDialog(
      context: context,
      title: suspended ? 'Suspend user?' : 'Unsuspend user?',
      message: suspended
          ? 'Are you sure you want to suspend ${user.username}? They will be signed out of the app.'
          : 'Are you sure you want to unsuspend ${user.username}? They will be able to sign in again.',
      confirmLabel: suspended ? 'Suspend' : 'Unsuspend',
      confirmColor: suspended ? Colors.redAccent : Colors.green,
    );

    if (!confirmed) return;

    try {
      await UserService.setUserSuspended(user.id, suspended);
      if (!mounted) return;
      setState(() {
        final index = _users.indexWhere((item) => item.id == user.id);
        if (index != -1) {
          _users[index] = user.copyWith(isSuspended: suspended);
        }
      });
      _showMessage(suspended ? 'User suspended.' : 'User unsuspended.');
    } catch (error) {
      _showMessage('Could not update user: $error');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _signOut() async {
    Navigator.pop(context);
    await UserService.signOut();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    if (!UserService.isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin Users')),
        body: const Center(child: Text('Admin access required.')),
      );
    }

    final users = _filteredUsers;
    return Theme(
      data: Theme.of(context),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Admin Users'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(68),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: AppSearchField(
                hintText: 'Search users...',
                value: _searchQuery,
                onChanged: (value) => setState(() => _searchQuery = value),
              ),
            ),
          ),
        ),
        drawer: Drawer(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              SizedBox(
                height: 120,
                child: DrawerHeader(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  child: const Align(
                    alignment: Alignment.bottomLeft,
                    child: Text(
                      'Admin Panel',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
              ValueListenableBuilder<ThemeMode>(
                valueListenable: themeNotifier,
                builder: (context, currentMode, child) {
                  final isDarkMode = currentMode == ThemeMode.dark;
                  return SwitchListTile(
                    title: const Text('Dark Mode'),
                    secondary: Icon(
                      isDarkMode ? Icons.dark_mode : Icons.light_mode,
                    ),
                    value: isDarkMode,
                    onChanged: (value) {
                      themeNotifier.value = value
                          ? ThemeMode.dark
                          : ThemeMode.light;
                    },
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: const Text('Profile Settings'),
                onTap: () async {
                  Navigator.pop(context);
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const Settings()),
                  );
                  if (mounted) await _loadUsers();
                },
              ),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.redAccent),
                title: const Text(
                  'Sign Out',
                  style: TextStyle(color: Colors.redAccent),
                ),
                onTap: _signOut,
              ),
            ],
          ),
        ),
        body: _isLoading
            ? const AppLoadingState()
            : users.isEmpty
            ? AppEmptyState(
                message: _searchQuery.isEmpty
                    ? 'No users found.'
                    : 'No matching users found.',
              )
            : SafeArea(
                child: RefreshIndicator(
                  onRefresh: _loadUsers,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: users.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final user = users[index];
                      final isCurrentUser =
                          user.id == UserService.currentUser?.id;
                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                          ),
                          leading: CircleAvatar(
                            backgroundColor: user.isSuspended
                                ? Colors.redAccent.withValues(alpha: 0.15)
                                : Colors.lightBlueAccent.withValues(
                                    alpha: 0.18,
                                  ),
                            child: Icon(
                              user.isSuspended ? Icons.block : Icons.person,
                              color: user.isSuspended
                                  ? Colors.redAccent
                                  : Colors.lightBlueAccent.shade700,
                            ),
                          ),
                          title: Text(
                            user.username,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${user.contact}\n${user.isSuspended ? 'Suspended' : 'Active'}',
                          ),
                          isThreeLine: true,
                          trailing: Switch(
                            value: user.isSuspended,
                            activeThumbColor: Colors.redAccent,
                            onChanged: isCurrentUser
                                ? null
                                : (value) => _setSuspended(user, value),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
      ),
    );
  }
}
