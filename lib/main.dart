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

// ValueNotifier variable for light or dark mode
final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);

// GlobalKey variable for opening chats from notifications
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
final _scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

// Function to start the app
Future<void> main() async {
  // Let Flutter use platform features during startup
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase credentials
  await Supabase.initialize(
    url: 'https://nzhvcimukrvdpraghymh.supabase.co',
    publishableKey: 'sb_publishable_SX0tAi9EkrbSaHEf1nyl9w_VLXVQbiR',
  );

  // Initialize local system notifications
  await initNotifications();
  ChatNotificationService.start();

  UserService.authChanges.listen((state) {
    if (state.event != AuthChangeEvent.signedOut) return;

    _scaffoldMessengerKey.currentState
      ?..clearSnackBars()
      ..removeCurrentSnackBar();
    themeNotifier.value = ThemeMode.light;
  }, onError: (Object error) => debugPrint('Auth state error: $error'));

  // Setup preferred orientations and launch application
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp])
      .then((_) => runApp(const MyApp()));
}

// Class that sets the theme and routes
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Changes the theme based on the current mode
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, currentMode, child) {
        // MaterialApp widget for the app theme and page routes
        return MaterialApp(
          title: 'Lost and Found',
          // Share the navigator with the notification tap handler
          navigatorKey: navigatorKey,
          scaffoldMessengerKey: _scaffoldMessengerKey,
          debugShowCheckedModeBanner: false,
          themeMode: currentMode,
          // Light Mode Theme
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.lightBlueAccent,
            ),
            useMaterial3: true,
            // Use the same font on the light and dark screens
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
          // Check the saved session when the app starts
          home: const AuthGate(),
          // Match each route name to the page it opens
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
      return const NavBar();
    }
    return const LoginPage();
  }
}

