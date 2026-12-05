import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lost_and_found/app_routes.dart';
import 'package:lost_and_found/pages/home.dart';
import 'package:lost_and_found/pages/login.dart';
import 'package:lost_and_found/widgets/navbar.dart';
import 'package:lost_and_found/pages/draft.dart';
import 'package:lost_and_found/pages/forgot_password.dart';
import 'package:lost_and_found/pages/signup.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:lost_and_found/widgets/notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// controller to manage dark and light mode
final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);

// Global navigator key to navigate to ChatPage from notification callbacks
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase credentials
  await Supabase.initialize(
    url: 'https://nzhvcimukrvdpraghymh.supabase.co',
    publishableKey: 'sb_publishable_SX0tAi9EkrbSaHEf1nyl9w_VLXVQbiR',
  );

  // Initialize local system notifications
  await initNotifications();

  // Setup preferred orientations and launch application
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp])
      .then((_) => runApp(const MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Changes the theme based on the current mode
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, currentMode, child) {
        return MaterialApp(
          title: 'Lost and Found',
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: false,
          themeMode: currentMode,
          // Light Mode Theme
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.lightBlueAccent,
            ),
            useMaterial3: true,
            fontFamily: 'HelveticaNeue',
          ),
          // Dark Mode Theme
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.blueAccent,
              brightness: Brightness.dark,
            ),
            useMaterial3: true,
            fontFamily: 'HelveticaNeue',
          ),
          home: const AuthGate(),
          routes: {
            AppRoutes.home: (context) => const Home(),
            AppRoutes.login: (context) => const LoginPage(),
            AppRoutes.signup: (context) => const SignupPage(),
            AppRoutes.forgotPassword: (context) => const ForgotPasswordPage(),
            AppRoutes.homepage: (context) => const NavBar(),
            AppRoutes.drafts: (context) => const DraftPage(),
          },
        );
      },
    );
  }
}

// Check if the user is signed in or not
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final session = UserService.currentSession;
    if (session != null) {
      ChatNotificationService.listenForIncomingMessages();
      return const NavBar();
    }
    return const LoginPage();
  }
}
