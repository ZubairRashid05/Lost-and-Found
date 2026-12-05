import 'package:flutter/material.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'login.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _sent = false;
  bool _verified = false;
  bool _loading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim().toLowerCase();
    final code = _code.text.trim();
    if (!_sent && !UserService.isEmail(email)) {
      _message('Enter the email address on your account.');
      return;
    }
    if (_sent && !_verified && code.isEmpty) {
      _message('Enter the verification code from your email.');
      return;
    }
    if (_verified && !UserService.isStrongPassword(_password.text)) {
      _message(UserService.passwordRequirementsMessage);
      return;
    }
    if (_verified && _password.text != _confirmPassword.text) {
      _message('New password and confirmation do not match.');
      return;
    }
    setState(() => _loading = true);
    try {
      if (!_sent) {
        await UserService.requestPasswordReset(email);
        setState(() => _sent = true);
        _message('Check your email for a password reset code.');
      } else if (!_verified) {
        await UserService.verifyEmailOtp(email, code, type: OtpType.recovery);
        setState(() => _verified = true);
        _message('Code verified. Choose a new password.');
      } else {
        await UserService.updatePassword(newPassword: _password.text);
        if (!mounted) return;
        _message('Password updated. You can sign in now.');
        Navigator.pop(context);
      }
    } on AuthException catch (error) {
      if (mounted) {
        _message(
          UserService.friendlyAuthError(
            error,
            fallback:
                'We couldn’t complete password recovery. Please try again.',
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        _message('Could not complete password recovery. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Forgot password')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(32),
        children: [
          const Text('Recover your account', style: authTitleStyle),
          const SizedBox(height: 12),
          Text(
            _verified
                ? 'Choose a new password.'
                : 'We will send a verification code to your email.',
          ),
          const SizedBox(height: 28),
          AuthField(
            label: 'Email',
            hint: 'you@example.com',
            controller: _email,
            keyboardType: TextInputType.emailAddress,
          ),
          if (_sent && !_verified) ...[
            const SizedBox(height: 18),
            AuthField(
              label: 'Verification code',
              hint: 'Six-digit code',
              controller: _code,
              keyboardType: TextInputType.number,
            ),
          ],
          if (_verified) ...[
            const SizedBox(height: 18),
            AuthField(
              label: 'New password',
              hint: '8+ chars, upper, lower, number, symbol',
              controller: _password,
              obscureText: _obscurePassword,
              suffixIcon: IconButton(
                tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            const SizedBox(height: 18),
            AuthField(
              label: 'Confirm new password',
              hint: 'Repeat your password',
              controller: _confirmPassword,
              obscureText: _obscureConfirmPassword,
              suffixIcon: IconButton(
                tooltip: _obscureConfirmPassword
                    ? 'Show password'
                    : 'Hide password',
                onPressed: () => setState(
                  () => _obscureConfirmPassword = !_obscureConfirmPassword,
                ),
                icon: Icon(
                  _obscureConfirmPassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
          ],
          const SizedBox(height: 28),
          AuthPrimaryButton(
            label: _loading
                ? 'Please wait...'
                : _verified
                ? 'Update password'
                : _sent
                ? 'Verify code'
                : 'Send code',
            onPressed: _loading ? null : _submit,
          ),
        ],
      ),
    ),
  );
}
