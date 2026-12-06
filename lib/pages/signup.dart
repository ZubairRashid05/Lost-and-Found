import 'package:flutter/material.dart';
import 'package:lost_and_found/app_routes.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'login.dart';

// Class that shows signup and email verification
class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  // TextEditingController variable for the new username field
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  // TextEditingController variable for the signup password field
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();
  // Boolean variable for whether to hide the password
  bool _obscurePassword = true;
  // Boolean variable for whether signup or verification is running
  bool _isLoading = false;
  // String variable for the email waiting for verification
  String? _pendingEmail;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  // Function to create the account or check the code
  Future<void> _handleSignup() async {
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;
    // String variable for the digits from the typed code
    final code = _codeController.text.replaceAll(RegExp(r'\D'), '');
    // Validate the signup fields before creating the account
    if (_pendingEmail == null &&
        (username.isEmpty || !UserService.isEmail(email) || password.isEmpty)) {
      _showMessage('Enter a username, valid email address and password.');
      return;
    }
    // Check the password rules before creating the account
    if (_pendingEmail == null && !UserService.isStrongPassword(password)) {
      _showMessage(UserService.passwordRequirementsMessage);
      return;
    }
    // Ask for the emailed code before continuing with verification
    if (_pendingEmail != null && code.isEmpty) {
      _showMessage('Enter the verification code from your email.');
      return;
    }
    setState(() => _isLoading = true);
    try {
      // AuthResponse variable for the signup or verification result
      final response = _pendingEmail != null
          ? await UserService.verifyEmailOtp(
              _pendingEmail!,
              code,
              type: OtpType.signup,
            )
          : await UserService.createUser(
              email: email,
              username: username,
              password: password,
            );
      // Skip the update if signup closed
      if (!mounted) return;
      // Open the home screen when Supabase returns a signed-in session
      if (response.session != null) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.homepage,
          (route) => false,
        );
      } else {
        // Ask for the email code if there is no session
        setState(() => _pendingEmail = email);
        _showMessage('Check your email for a six-digit verification code.');
      }
    } on AuthException catch (error) {
      if (mounted) {
        _showMessage(
          UserService.friendlyAuthError(
            error,
            fallback: 'We couldn’t create your account. Please try again.',
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        _showMessage('We couldn’t create your account. Please try again.');
      }
    } finally {
      // Turn the form back on when the request ends
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // Function to show the signup form or code field
  @override
  Widget build(BuildContext context) => Scaffold(
    // Scaffold background for the signup screen
    backgroundColor: Colors.white,
    // SafeArea widget to keep the signup form clear of system bars
    body: SafeArea(
      // Scroll view to keep fields reachable when the keyboard opens
      child: SingleChildScrollView(
        // Space around the signup form with extra room above it
        padding: const EdgeInsets.fromLTRB(32, 100, 32, 24),
        child: ConstrainedBox(
          // Keep the signup form from getting too wide
          constraints: const BoxConstraints(maxWidth: 430),
          // Group the signup fields for autofill
          child: AutofillGroup(
            // Column widget to stack the signup fields and button
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Sign Up', style: authTitleStyle),
                const SizedBox(height: 27),
                AuthField(
                  label: 'Email',
                  hint: 'you@example.com',
                  controller: _emailController,
                  // Open the email keyboard for the signup address
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                ),
                // Space between the email and username fields
                const SizedBox(height: 18),
                AuthField(
                  label: 'Username',
                  hint: 'Your username',
                  controller: _usernameController,
                  // Mark this as a new username for autofill
                  autofillHints: const [AutofillHints.newUsername],
                ),
                // Space between the username and password fields
                const SizedBox(height: 18),
                AuthField(
                  label: 'Password',
                  hint: 'Your password',
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  // Mark this as a new password for the device
                  autofillHints: const [AutofillHints.newPassword],
                  suffixIcon: IconButton(
                    tooltip: _obscurePassword
                        ? 'Show password'
                        : 'Hide password',
                    // Show or hide the signup password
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
                // Show the code field while waiting for verification
                if (_pendingEmail != null) ...[
                  const SizedBox(height: 18),
                  AuthField(
                    label: 'Email verification code',
                    hint: '6-digit code sent to $_pendingEmail',
                    controller: _codeController,
                    // Use the number keyboard for the email code
                    keyboardType: TextInputType.number,
                  ),
                ],
                const SizedBox(height: 21),
                AuthPrimaryButton(
                  // Change the button label after the code is sent
                  label: _isLoading
                      ? 'Please wait...'
                      : _pendingEmail == null
                      ? 'Continue'
                      : 'Verify email',
                  // Disable the button while the request is running
                  onPressed: _isLoading ? null : _handleSignup,
                ),
                // Space between the signup button and login link
                const SizedBox(height: 16),
                // Row widget to put the login prompt and link together on the right
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    const Text(
                      'Already have an account?',
                      style: TextStyle(fontSize: 12, color: Color(0xFF8B9CB0)),
                    ),
                    TextButton(
                      // Return to the login screen when the user taps Login
                      onPressed: () => Navigator.pop(context),
                      style: authLinkButtonStyle,
                      child: const Text('Login'),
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
