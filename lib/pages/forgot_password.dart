import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Title font style for authentication pages.
const authTitleStyle = TextStyle(
  fontSize: 30,
  fontWeight: FontWeight.w700,
  color: Color(0xFF26384C),
);

const authMutedColor = Color(0xFFD1D7DF);
const authAccentColor = Color(0xFF71C9ED);
final authLinkButtonStyle = TextButton.styleFrom(
  foregroundColor: authAccentColor,
  padding: EdgeInsets.zero,
  textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
);

// Reusable styled form input text field
class AuthField extends StatelessWidget {
  const AuthField({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    this.keyboardType,
    this.obscureText = false,
    this.suffixIcon,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final bool obscureText;
  final Widget? suffixIcon;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    keyboardType: keyboardType,
    obscureText: obscureText,
    style: const TextStyle(fontSize: 13, color: Color(0xFF42536A)),
    decoration: InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(fontSize: 10, color: authAccentColor),
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 12, color: authMutedColor),
      suffixIcon: suffixIcon,
      suffixIconConstraints: const BoxConstraints(minWidth: 28),
      contentPadding: const EdgeInsets.only(bottom: 9),
      isDense: true,
      enabledBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: Color(0xFFE2E5EA)),
      ),
      focusedBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: authAccentColor, width: 1.5),
      ),
    ),
  );
}

// Primary submit button for authentication pages.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 44,
    child: ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: authAccentColor,
        foregroundColor: Colors.white,
        elevation: 3,
        shadowColor: authAccentColor.withValues(alpha: .28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    ),
  );
}

// Forgot Password page for resetting user password.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _emailController = TextEditingController();
  final _confirmEmailController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _confirmEmailController.dispose();
    super.dispose();
  }

  final supabase = Supabase.instance.client;

  Future<void> _handleResetPassword() async {
    final email = _emailController.text.trim();
    final confirmEmail = _confirmEmailController.text.trim();

    if (email.isEmpty || confirmEmail.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all fields')),
      );
      return;
    }

    if (email != confirmEmail) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Email addresses do not match')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await supabase.auth.resetPasswordForEmail(email);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password reset email sent. Please check your inbox.'),
        ),
      );
      Navigator.pop(context);
    } on AuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reset failed: ${error.message}')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reset failed: $error')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 100, 32, 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Reset Password', style: authTitleStyle),
              const SizedBox(height: 7),
              const Text(
                'Enter your email address to reset your password.',
                style: TextStyle(fontSize: 12, color: Color(0xFF8B9CB0)),
              ),
              const SizedBox(height: 25),
              AuthField(
                label: 'Email',
                hint: 'example@email.com',
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 18),
              AuthField(
                label: 'Confirm Email',
                hint: 'Re-enter your email',
                controller: _confirmEmailController,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 25),
              AuthPrimaryButton(
                label: _isLoading ? 'Sending...' : 'Send Reset Link',
                onPressed: _isLoading ? null : _handleResetPassword,
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const Text(
                    'Remember your password?',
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
  );
}
