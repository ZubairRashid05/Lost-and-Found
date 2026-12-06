import 'package:flutter/material.dart';
import 'package:lost_and_found/app_routes.dart';
import 'package:lost_and_found/main.dart';
import 'package:lost_and_found/model/user.dart';
import 'package:lost_and_found/pages/settings.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:lost_and_found/widgets/common_widgets.dart';

// Class that shows the admin tools for managing user accounts
class ManageUsersPage extends StatefulWidget {
  const ManageUsersPage({super.key});

  @override
  State<ManageUsersPage> createState() => _ManageUsersPageState();
}

class _ManageUsersPageState extends State<ManageUsersPage> {
  // List variable for the accounts shown to the admin
  List<UserProfile> _users = [];
  // Boolean variable for whether the first load is running
  bool _isLoading = true;
  // Boolean variable for whether the accounts have loaded before
  bool _hasLoaded = false;
  // String variable for the account search text
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  // Function to load the user accounts from Supabase
  Future<void> _loadUsers() async {
    final isInitialLoad = !_hasLoaded;
    // Show the spinner only until an initial load succeeds
    if (isInitialLoad && mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final users = await UserService.getAllUsers();
      // Use the result only if the page is open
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

  // Function to filter the accounts by the search text
  List<UserProfile> get _filteredUsers {
    // String variable for the search text in lowercase with spaces trimmed
    final query = _searchQuery.trim().toLowerCase();
    // Show all users when the search field is empty
    if (query.isEmpty) return _users;

    return _users.where((user) {
      return user.username.toLowerCase().contains(query) ||
          user.email.toLowerCase().contains(query);
    }).toList();
  }

  // Function to confirm a suspension or restoration
  Future<void> _setSuspended(UserProfile user, bool suspended) async {
    // Keep the admin from suspending their own account here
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

    // Keep the same status if the admin cancels
    if (!confirmed) return;

    try {
      await UserService.setUserSuspended(user.id, suspended);
      if (!mounted) return;
      // Update the displayed user after Supabase saves the change
      setState(() {
        // Integer variable for the user's position in the list
        final index = _users.indexWhere((item) => item.id == user.id);
        // Update the account if it is still in the list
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

  // Function to sign out and return to the login screen
  Future<void> _signOut() async {
    Navigator.pop(context);
    await UserService.signOut();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (_) => false);
  }

  // Function to show the accounts and admin actions
  @override
  Widget build(BuildContext context) {
    // Show an access message for regular users
    if (!UserService.isAdmin) {
      // Scaffold widget for the admin access message
      return Scaffold(
        appBar: AppBar(title: const Text('Admin Users')),
        body: const Center(child: Text('Admin access required.')),
      );
    }

    // List variable for accounts that match the search
    final users = _filteredUsers;
    return Theme(
      data: Theme.of(context),
      // Scaffold widget for the admin user list and menu
      child: Scaffold(
        // AppBar widget with the page title and search field
        appBar: AppBar(
          title: const Text('Admin Users'),
          bottom: PreferredSize(
            // Reserve space under the title for search
            preferredSize: const Size.fromHeight(68),
            child: Padding(
              // Space below the search box and along its sides
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: AppSearchField(
                hintText: 'Search users...',
                value: _searchQuery,
                // Run the user search again when the text changes
                onChanged: (value) => setState(() => _searchQuery = value),
              ),
            ),
          ),
        ),
        drawer: Drawer(
          // ListView widget so the admin menu can scroll
          child: ListView(
            // Remove extra space above the drawer header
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
                    // Update the app theme when the admin flips the switch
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
                // Open settings and refresh the user list when it closes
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
                // Sign out from the user management menu
                onTap: _signOut,
              ),
            ],
          ),
        ),
        // Show a spinner, an empty message, or the user list
        body: _isLoading
            ? const AppLoadingState()
            : users.isEmpty
            ? AppEmptyState(
                message: _searchQuery.isEmpty
                    ? 'No users found.'
                    : 'No matching users found.',
              )
            : SafeArea(
                // RefreshIndicator widget to reload users when the user pulls down
                child: RefreshIndicator(
                  onRefresh: _loadUsers,
                  // ListView widget for the user cards
                  child: ListView.separated(
                    // Space around the user cards
                    padding: const EdgeInsets.all(16),
                    itemCount: users.length,
                    // Leave a gap between user cards
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      // UserProfile variable for the account for this row
                      final user = users[index];
                      final isCurrentUser =
                          user.id == UserService.currentUser?.id;
                      // Card widget for one user's details and suspension switch
                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          // Space inside the left and right sides of the user tile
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
                            '${user.email}\n${user.isSuspended ? 'Suspended' : 'Active'}',
                          ),
                          isThreeLine: true,
                          trailing: Switch(
                            value: user.isSuspended,
                            activeThumbColor: Colors.redAccent,
                            // Disable the switch for the signed-in admin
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
