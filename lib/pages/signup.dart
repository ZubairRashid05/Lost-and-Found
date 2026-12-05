import 'package:flutter/material.dart';
import 'package:lost_and_found/app_routes.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'login.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _pendingEmail;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _handleSignup() async {
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;
    final code = _codeController.text.replaceAll(RegExp(r'\D'), '');
    if (_pendingEmail == null &&
        (username.isEmpty || !UserService.isEmail(email) || password.isEmpty)) {
      _showMessage('Enter a username, valid email address and password.');
      return;
    }
    if (_pendingEmail == null && !UserService.isStrongPassword(password)) {
      _showMessage(UserService.passwordRequirementsMessage);
      return;
    }
    if (_pendingEmail != null && code.isEmpty) {
      _showMessage('Enter the verification code from your email.');
      return;
    }
    setState(() => _isLoading = true);
    try {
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
      if (!mounted) return;
      if (response.session != null) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.homepage,
          (route) => false,
        );
      } else {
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
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 100, 32, 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Sign Up', style: authTitleStyle),
                const SizedBox(height: 27),
                AuthField(
                  label: 'Email',
                  hint: 'you@example.com',
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                ),
                const SizedBox(height: 18),
                AuthField(
                  label: 'Username',
                  hint: 'Your username',
                  controller: _usernameController,
                  autofillHints: const [AutofillHints.newUsername],
                ),
                const SizedBox(height: 18),
                AuthField(
                  label: 'Password',
                  hint: 'Your password',
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  autofillHints: const [AutofillHints.newPassword],
                  suffixIcon: IconButton(
                    tooltip: _obscurePassword
                        ? 'Show password'
                        : 'Hide password',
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
                if (_pendingEmail != null) ...[
                  const SizedBox(height: 18),
                  AuthField(
                    label: 'Email verification code',
                    hint: '6-digit code sent to $_pendingEmail',
                    controller: _codeController,
                    keyboardType: TextInputType.number,
                  ),
                ],
                const SizedBox(height: 21),
                AuthPrimaryButton(
                  label: _isLoading
                      ? 'Please wait...'
                      : _pendingEmail == null
                      ? 'Continue'
                      : 'Verify email',
                  onPressed: _isLoading ? null : _handleSignup,
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    const Text(
                      'Already have an account?',
                      style: TextStyle(fontSize: 12, color: Color(0xFF8B9CB0)),
                    ),
                    TextButton(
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
