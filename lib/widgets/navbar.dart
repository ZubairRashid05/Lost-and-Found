import 'package:flutter/material.dart';
import 'package:google_nav_bar/google_nav_bar.dart';
import 'package:lost_and_found/pages/home.dart';
import 'package:lost_and_found/pages/create.dart';
import 'package:lost_and_found/pages/inbox.dart';
import 'package:lost_and_found/pages/profile.dart';
import 'package:lost_and_found/pages/admin.dart';
import 'package:lost_and_found/services/user_service.dart';

class NavBar extends StatefulWidget {
  const NavBar({super.key});

  @override
  State<NavBar> createState() => _NavBar();
}

// Keep track of the page the user is on
class _NavBar extends State<NavBar> {
  int _selectedPage = 0;
  late final bool _isAdmin;
  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _isAdmin = UserService.isAdmin;
    _pages = [
      const Home(),
      const Request(),
      const Inbox(),
      _isAdmin ? const AdminPage() : const Profile(),
    ];
  }

  void _navigateBottomBar(int index) {
    setState(() {
      _selectedPage = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    // change the colors to match the current theme
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBody: true,
      // Keep each tab mounted so returning to Home does not recreate it or
      // fetch the products again. Home still refreshes through pull-to-refresh.
      body: IndexedStack(index: _selectedPage, children: _pages),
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
              tabs: [
                const GButton(icon: Icons.home, text: "Home"),
                const GButton(icon: Icons.add_circle_outline, text: "Create"),
                const GButton(
                  icon: Icons.local_post_office_outlined,
                  text: "Inbox",
                ),
                GButton(
                  icon: _isAdmin
                      ? Icons.admin_panel_settings_outlined
                      : Icons.person,
                  text: _isAdmin ? "Admin" : "Profile",
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
