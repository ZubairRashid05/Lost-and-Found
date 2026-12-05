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

class NavBar extends StatefulWidget {
  const NavBar({super.key});

  @override
  State<NavBar> createState() => _NavBar();
}

// Keep track of the page the user is on
class _NavBar extends State<NavBar> with WidgetsBindingObserver {
  int _selectedPage = 0;
  late final PageController _pageController;
  late final bool _isAdmin;
  late final List<Widget> _pages;
  RealtimeChannel? _suspensionChannel;
  bool _handlingSuspension = false;

  @override
  void initState() {
    super.initState();
    _isAdmin = UserService.isAdmin;
    _pageController = PageController();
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

  void _subscribeToSuspension() {
    final user = UserService.authUser;
    if (user == null) return;

    _suspensionChannel = Supabase.instance.client
        .channel('suspension-${user.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'users',
          callback: (payload) {
            if (payload.newRecord['id'] == user.id &&
                payload.newRecord['is_suspended'] == true) {
              _handleSuspension();
            }
          },
        )
        .subscribe();
  }

  Future<void> _checkSuspension() async {
    if (_handlingSuspension || UserService.authUser == null) return;

    try {
      if (await UserService.isCurrentUserSuspended()) {
        await _handleSuspension();
      }
    } catch (error) {
      debugPrint('Could not check account suspension: $error');
    }
  }

  Future<void> _handleSuspension() async {
    if (_handlingSuspension || !mounted) return;
    _handlingSuspension = true;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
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
      await UserService.signOut();
    }

    if (!mounted) return;
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkSuspension();
    }
  }

  void _navigateBottomBar(int index) {
    if (index < 0 || index >= _pages.length || index == _selectedPage) {
      return;
    }

    _pageController.jumpToPage(index);
  }

  void _onPageChanged(int index) {
    if (_selectedPage != index) {
      setState(() => _selectedPage = index);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final channel = _suspensionChannel;
    if (channel != null) {
      Supabase.instance.client.removeChannel(channel);
    }
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // change the colors to match the current theme
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBody: true,
      // Keep each tab mounted so returning to Home does not recreate it or
      // fetch the products again. Home still refreshes through pull-to-refresh.
      body: PageView(
        controller: _pageController,
        onPageChanged: _onPageChanged,
        children: _pages,
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          margin: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isDark ? Colors.grey.shade900 : Colors.white,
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
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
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
              padding: const EdgeInsets.all(10),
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
