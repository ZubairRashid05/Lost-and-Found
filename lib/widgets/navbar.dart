import 'package:flutter/material.dart';
import 'package:lost_and_found/app_routes.dart';
import 'package:google_nav_bar/google_nav_bar.dart';
import 'package:lost_and_found/pages/home.dart';
import 'package:lost_and_found/pages/create.dart';
import 'package:lost_and_found/pages/inbox.dart';
import 'package:lost_and_found/pages/profile.dart';
import 'package:lost_and_found/pages/manage_posts.dart';
import 'package:lost_and_found/pages/manage_users.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Class that holds the main tabs
class NavBar extends StatefulWidget {
  const NavBar({super.key});

  @override
  State<NavBar> createState() => _NavBar();
}

// Class that tracks the current tab and handles account suspension
class _NavBar extends State<NavBar> with WidgetsBindingObserver {
  // Integer variable for the active tab number
  int _selectedPage = 0;
  // PageController variable for switching between tabs
  late final PageController _pageController;
  // Boolean variable for whether to show the admin tabs
  late final bool _isAdmin;
  late final List<Widget> _pages;
  // RealtimeChannel variable for watching for account suspension
  RealtimeChannel? _suspensionChannel;
  // Boolean variable for whether suspension is already being handled
  bool _handlingSuspension = false;

  // Function to set up the tabs and watch the account
  @override
  void initState() {
    super.initState();
    _isAdmin = UserService.isAdmin;
    _pageController = PageController();
    // Show different tabs for admins and regular users
    _pages = _isAdmin
        ? [
            const _KeepAlivePage(child: ManagePostsPage()),
            const _KeepAlivePage(child: ManageUsersPage()),
            const _KeepAlivePage(child: Inbox()),
          ]
        : [
            const _KeepAlivePage(child: Home()),
            const _KeepAlivePage(child: Request()),
            const _KeepAlivePage(child: Inbox()),
            const _KeepAlivePage(child: Profile()),
          ];
    WidgetsBinding.instance.addObserver(this);
    _subscribeToSuspension();
    _checkSuspension();
  }

  // Function to watch for account suspension
  void _subscribeToSuspension() {
    final user = UserService.authUser;
    // Start watching only when the user is signed in
    if (user == null) return;

    _suspensionChannel = Supabase.instance.client
        .channel('suspension-${user.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'users',
          callback: (payload) {
            // Handle this update only if it suspends the current user
            if (payload.newRecord['id'] == user.id &&
                payload.newRecord['is_suspended'] == true) {
              _handleSuspension();
            }
          },
        )
        .subscribe();
  }

  // Function to ask Supabase whether the current account is suspended
  Future<void> _checkSuspension() async {
    // Skip if already handling suspension or signed out
    if (_handlingSuspension || UserService.authUser == null) return;

    try {
      // Show the suspension dialog if the profile is marked suspended
      if (await UserService.isCurrentUserSuspended()) {
        await _handleSuspension();
      }
    } catch (error) {
      debugPrint('Could not check account suspension: $error');
    }
  }

  // Function to explain the suspension before signing the user out
  Future<void> _handleSuspension() async {
    // Show the dialog once if the page is open
    if (_handlingSuspension || !mounted) return;
    _handlingSuspension = true;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        // Row widget to put the warning icon beside the dialog title
        title: const Row(
          children: [
            Icon(Icons.block, color: Colors.redAccent),
            SizedBox(width: 8),
            Expanded(child: Text('Account suspended')),
          ],
        ),
        content: const Text(
          'Your account has been suspended by an administrator. You have been signed out.',
        ),
        actions: [
          FilledButton(
            // Close the warning when the user taps OK
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );

    try {
      await UserService.signOutAllDevices();
    } catch (error) {
      debugPrint('Could not sign out suspended account: $error');
      // Sign out on this device if signing out everywhere fails
      await UserService.signOut();
    }

    // Return to login only if the navigation screen still exists
    if (!mounted) return;
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  // Function to check the account when the app reopens
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkSuspension();
    }
  }

  // Function to open the selected tab
  void _navigateBottomBar(int index) {
    // Ignore invalid tabs and the current tab
    if (index < 0 || index >= _pages.length || index == _selectedPage) {
      return;
    }

    _pageController.jumpToPage(index);
  }

  // Function to highlight the open tab
  void _onPageChanged(int index) {
    // Change the highlight if the tab changed
    if (_selectedPage != index) {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => _selectedPage = index);
    }
  }

  // Function to remove listeners and release the page controller
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final channel = _suspensionChannel;
    // Remove the suspension listener if it was started
    if (channel != null) {
      Supabase.instance.client.removeChannel(channel);
    }
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Boolean variable for whether the theme is dark
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Scaffold widget for the tab pages and bottom bar
    return Scaffold(
      // Let the page extend behind the bottom bar
      extendBody: true,
      // Keep the loaded posts when switching tabs
      // Pull down on Home to refresh the posts
      body: PageView(
        // Use the page controller to switch tabs
        controller: _pageController,
        // Update the highlighted tab when the visible page changes
        onPageChanged: _onPageChanged,
        children: _pages,
      ),
      // SafeArea widget to keep the bottom bar above the system gesture area
      bottomNavigationBar: SafeArea(
        // Container widget for the rounded bottom bar and its shadow
        child: Container(
          // Space between the bar and the screen edges
          margin: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isDark ? Colors.grey.shade900 : Colors.white,
            // Round the ends of the bottom navigation bar
            borderRadius: BorderRadius.circular(80),
            boxShadow: [
              BoxShadow(
                blurRadius: 20,
                color: isDark
                    ? Colors.black.withValues(alpha: .5)
                    : Colors.black.withValues(alpha: .1),
              ),
            ],
          ),
          child: Padding(
            // Space inside the rounded bar around the tab buttons
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            // GNav widget to show the tabs and highlight the selected one
            child: GNav(
              selectedIndex: _selectedPage,
              color: isDark ? Colors.white70 : Colors.black,
              backgroundColor: Colors.transparent,
              activeColor: isDark
                  ? Colors.lightBlueAccent.shade100
                  : Colors.lightBlueAccent.shade700,
              tabBackgroundColor: isDark
                  ? Colors.grey.shade800
                  : Colors.grey.shade200,
              // Space inside each tab button
              padding: const EdgeInsets.all(10),
              // Space between the icon and text in a tab
              gap: 15,
              onTabChange: _navigateBottomBar,
              tabs: _isAdmin
                  ? const [
                      GButton(
                        icon: Icons.admin_panel_settings_outlined,
                        text: "Posts",
                      ),
                      GButton(icon: Icons.people_outline, text: "Users"),
                      GButton(
                        icon: Icons.local_post_office_outlined,
                        text: "Inbox",
                      ),
                    ]
                  : const [
                      GButton(icon: Icons.home, text: "Home"),
                      GButton(icon: Icons.add_circle_outline, text: "Create"),
                      GButton(
                        icon: Icons.local_post_office_outlined,
                        text: "Inbox",
                      ),
                      GButton(icon: Icons.person, text: "Profile"),
                    ],
            ),
          ),
        ),
      ),
    );
  }
}

// Class that keeps a tab loaded when switching pages
class _KeepAlivePage extends StatefulWidget {
  final Widget child;

  const _KeepAlivePage({required this.child});

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin<_KeepAlivePage> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
