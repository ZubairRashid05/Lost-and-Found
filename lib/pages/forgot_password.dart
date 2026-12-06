import 'package:flutter/material.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'login.dart';

// Class that resets a password with an email code
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  // TextEditingController variable for the reset email field
  final _email = TextEditingController();
  // TextEditingController variable for the emailed code field
  final _code = TextEditingController();
  // TextEditingController variable for the new password field
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  // Boolean variable for whether the reset email was sent
  bool _sent = false;
  // Boolean variable for whether the code was accepted
  bool _verified = false;
  // Boolean variable for whether a request is running
  bool _loading = false;
  // Boolean variable for whether to hide the new password
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  // Function to release the text controllers when the page closes
  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  // Function to handle the current step of the password reset
  Future<void> _submit() async {
    // String variable for the email in lowercase with spaces trimmed
    final email = _email.text.trim().toLowerCase();
    final code = _code.text.trim();
    // Check the fields for this step
    // Check the email before sending a code
    if (!_sent && !UserService.isEmail(email)) {
      _message('Enter the email address on your account.');
      return;
    }
    // Require a code before trying to verify the email
    if (_sent && !_verified && code.isEmpty) {
      _message('Enter the verification code from your email.');
      return;
    }
    // Check the password rules once the code has been verified
    if (_verified && !UserService.isStrongPassword(_password.text)) {
      _message(UserService.passwordRequirementsMessage);
      return;
    }
    // Check that both passwords match
    if (_verified && _password.text != _confirmPassword.text) {
      _message('New password and confirmation do not match.');
      return;
    }
    setState(() => _loading = true);
    try {
      // The first submit asks Supabase to email the code
      if (!_sent) {
        // Send the code to this email
        await UserService.requestPasswordReset(email);
        setState(() => _sent = true);
        _message('Check your email for a password reset code.');
      } else if (!_verified) {
        // Check the code with Supabase
        // Verify the code before showing the new password fields
        await UserService.verifyEmailOtp(email, code, type: OtpType.recovery);
        setState(() => _verified = true);
        _message('Code verified. Choose a new password.');
      } else {
        // Once the code is verified, submit the new password
        // Save the new password after the code has been verified
        await UserService.updatePassword(newPassword: _password.text);
        // Show success only if the page is open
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
      // Enable the submit button again once the request is finished
      if (mounted) setState(() => _loading = false);
    }
  }

  // Function to show feedback about the current reset step
  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // Function to show the fields for the current step
  @override
  // Scaffold widget for the password reset screen
  Widget build(BuildContext context) => Scaffold(
    // AppBar widget for the Forgot password title
    appBar: AppBar(title: const Text('Forgot password')),
    // SafeArea widget to keep the reset form clear of system bars
    body: SafeArea(
      // ListView widget to stack and scroll the reset fields
      child: ListView(
        // Space around the reset form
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
            // Show an example email in the address field
            hint: 'you@example.com',
            controller: _email,
            // Open the email keyboard for the address
            keyboardType: TextInputType.emailAddress,
          ),
          // Show the code field until the code is accepted
          if (_sent && !_verified) ...[
            // Space between the email and code fields
            const SizedBox(height: 18),
            AuthField(
              label: 'Verification code',
              hint: 'Six-digit code',
              controller: _code,
              // Open the number keyboard for the reset code
              keyboardType: TextInputType.number,
            ),
          ],
          // Show password fields after the code is accepted
          if (_verified) ...[
            const SizedBox(height: 18),
            AuthField(
              label: 'New password',
              hint: '8+ chars, upper, lower, number, symbol',
              controller: _password,
              // Hide the new password until the user asks to see it
              obscureText: _obscurePassword,
              suffixIcon: IconButton(
                tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                // Show or hide the new password when the eye button is tapped
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            // Space between the new password and its confirmation field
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
                // Give the confirmation field its own show or hide button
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
          // Space between the last field and the reset button
          const SizedBox(height: 28),
          AuthPrimaryButton(
            // Use a button label that matches the current reset step
            label: _loading
                ? 'Please wait...'
                : _verified
                ? 'Update password'
                : _sent
                ? 'Verify code'
                : 'Send code',
            // Turn off the reset button while waiting for Supabase
            onPressed: _loading ? null : _submit,
          ),
        ],
      ),
    ),
  );
}
