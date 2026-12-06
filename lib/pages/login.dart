import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lost_and_found/app_routes.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// TextStyle variable for the login and signup title style
const authTitleStyle = TextStyle(
  fontSize: 30,
  fontWeight: FontWeight.w700,
  color: Color(0xFF26384C),
);

const authMutedColor = Color(0xFFD1D7DF);
const authAccentColor = Color(0xFF71C9ED);
final authLinkButtonStyle = TextButton.styleFrom(
  foregroundColor: authAccentColor,
  // Remove extra space around the account links
  padding: EdgeInsets.zero,
  textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
);

// Function to keep authentication messages in light mode
SnackBar authSnackBar(String message) => SnackBar(
  backgroundColor: Colors.white,
  content: Text(message, style: const TextStyle(color: Color(0xFF26384C))),
);

// Class that shows a shared login text field
class AuthField extends StatelessWidget {
  const AuthField({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    this.keyboardType,
    this.obscureText = false,
    this.suffixIcon,
    this.autofillHints,
  });

  // String variable for the field label
  final String label;
  // String variable for the hint shown in an empty field
  final String hint;
  // TextEditingController variable for what the user types
  final TextEditingController controller;
  // TextInputType variable for the keyboard type for this field
  final TextInputType? keyboardType;
  final bool obscureText;
  // Widget variable for the optional button at the end of the field
  final Widget? suffixIcon;
  // Iterable variable for hints the device uses to fill account fields
  final Iterable<String>? autofillHints;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    // Choose the keyboard for this field
    keyboardType: keyboardType,
    // Hide the text when this is a password field and hiding is on
    obscureText: obscureText,
    autofillHints: autofillHints,
    style: const TextStyle(fontSize: 13, color: Color(0xFF42536A)),
    // Set the label, hint, and optional button inside the field
    decoration: InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(fontSize: 10, color: authAccentColor),
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 12, color: authMutedColor),
      suffixIcon: suffixIcon,
      suffixIconConstraints: const BoxConstraints(minWidth: 28),
      // Add space between the text and the underline
      contentPadding: const EdgeInsets.only(bottom: 9),
      isDense: true,
      enabledBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: Color(0xFFE2E5EA)),
      ),
      // Use the accent colour while the user types in the field
      focusedBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: authAccentColor, width: 1.5),
      ),
    ),
  );
}

// Class that shows the main account button
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  // String variable for the button label
  final String label;
  // VoidCallback variable for what happens when the button is tapped
  final VoidCallback? onPressed;

  @override
  // Function to build a full-width sign-in or signup button
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    // Keep the main button 44 pixels tall
    height: 44,
    child: ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: authAccentColor,
        foregroundColor: Colors.white,
        elevation: 3,
        shadowColor: authAccentColor.withValues(alpha: .28),
        // Give the main account button slightly rounded corners
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    ),
  );
}

// Class that shows the sign-in page
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // TextEditingController variable for the login name field
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  // Boolean variable for whether to hide the password
  bool _obscurePassword = true;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // Function to sign in with the entered details
  Future<void> _handleLogin() async {
    // String variable for the login name with spaces trimmed
    final username = _usernameController.text.trim();
    final password = _passwordController.text;

    // Require both values before asking Supabase to sign in
    if (username.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(authSnackBar('Enter your username and password'));
      return;
    }

    try {
      await UserService.signInWithUsername(username, password);

      // End the session when the account has been suspended
      if (await UserService.isCurrentUserSuspended()) {
        await UserService.signOutAllDevices();
        throw const AuthException('This account has been suspended.');
      }

      // Skip navigation if the login page closed
      if (!mounted) return;
      TextInput.finishAutofillContext(shouldSave: true);
      // Open Home and clear the login history
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.homepage,
        (route) => false,
      );
    } on AuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(authSnackBar(UserService.friendlyAuthError(error)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(authSnackBar(UserService.friendlyAuthError(error)));
    }
  }

  // Function to show the login form and account links
  @override
  Widget build(BuildContext context) => Scaffold(
    // Scaffold background for the login screen
    backgroundColor: Colors.white,
    // SafeArea widget to keep the login form clear of system bars
    body: SafeArea(
      // Scroll view so the fields can move up when the keyboard opens
      child: SingleChildScrollView(
        // Space around the login form with extra room above it
        padding: const EdgeInsets.fromLTRB(32, 100, 32, 24),
        child: ConstrainedBox(
          // Keep the form from getting too wide
          constraints: const BoxConstraints(maxWidth: 430),
          // Group the login fields for autofill
          child: AutofillGroup(
            // Column widget to show one login field below the other
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 22),
                const Text('Sign In', style: authTitleStyle),
                const SizedBox(height: 7),
                const Text(
                  'Hi there! Nice to see you again.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF8B9CB0)),
                ),
                const SizedBox(height: 25),
                AuthField(
                  label: 'Username or email',
                  hint: 'Your username or registered email',
                  controller: _usernameController,
                  // Let the device suggest a saved username or email
                  autofillHints: const [
                    AutofillHints.username,
                    AutofillHints.email,
                  ],
                ),
                const SizedBox(height: 18),
                AuthField(
                  label: 'Password',
                  hint: 'Your password',
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  // Let the device suggest a saved password
                  autofillHints: const [AutofillHints.password],
                  suffixIcon: IconButton(
                    tooltip: _obscurePassword
                        ? 'Show password'
                        : 'Hide password',
                    // Show or hide the password when the eye button is tapped
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 19,
                      color: authMutedColor,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                AuthPrimaryButton(label: 'Sign in', onPressed: _handleLogin),
                const SizedBox(height: 10),
                // Row widget for the signup prompt and link
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Don\'t have an account?',
                      style: TextStyle(fontSize: 12, color: Color(0xFF8B9CB0)),
                    ),
                    TextButton(
                      // Open the signup screen from this link
                      onPressed: () =>
                          Navigator.pushNamed(context, AppRoutes.signup),
                      style: authLinkButtonStyle,
                      child: const Text('Sign Up'),
                    ),
                  ],
                ),
                // Row widget for the guest link and password reset link
                Row(
                  children: [
                    // Give the guest link the left half of the row
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          // Let guests open the feed without signing in
                          onPressed: () => Navigator.pushNamedAndRemoveUntil(
                            context,
                            AppRoutes.home,
                            (route) => false,
                          ),
                          style: authLinkButtonStyle,
                          child: const Text('Continue as guest'),
                        ),
                      ),
                    ),
                    // Give the reset link the right half of the row
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          // Open the password reset screen from this link
                          onPressed: () => Navigator.pushNamed(
                            context,
                            AppRoutes.forgotPassword,
                          ),
                          style: authLinkButtonStyle,
                          child: const Text('Forgot password?'),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
