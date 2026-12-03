import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Title font style for login and signup pages.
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

// Primary submit button for login and signup pages.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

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

// Login page uses Supabase to authenticate user with email and password.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // Supabase authentication client instance.
  final supabase = Supabase.instance.client;

  // Authenticates user against Supabase using entered credentials.
  Future<void> _handleLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your email and password')),
      );
      return;
    }

    try {
      await supabase.auth.signInWithPassword(email: email, password: password);

      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/homepage', (route) => false);
    } on AuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Login failed: ${error.message}')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Login failed: $error')));
    }
  }

  // Build the page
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
              const SizedBox(height: 22),
              const Text('Sign In', style: authTitleStyle),
              const SizedBox(height: 7),
              const Text(
                'Hi there! Nice to see you again.',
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
                label: 'Password',
                hint: 'Your password',
                controller: _passwordController,
                obscureText: _obscurePassword,
                suffixIcon: IconButton(
                  tooltip: _obscurePassword ? 'Show password' : 'Hide password',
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
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pushNamed(context, '/forgot-password'),
                  style: authLinkButtonStyle,
                  child: const Text('Forgot Password?'),
                ),
              ),
              const SizedBox(height: 10),
              AuthPrimaryButton(label: 'Sign in', onPressed: _handleLogin),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const Text(
                    'Don\'t have an account?',
                    style: TextStyle(fontSize: 12, color: Color(0xFF8B9CB0)),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pushNamed(context, '/signup'),
                    style: authLinkButtonStyle,
                    child: const Text('Sign Up'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pushNamedAndRemoveUntil(
                      context,
                      '/home',
                      (route) => false,
                    ),
                    style: authLinkButtonStyle,
                    child: const Text('Continue as guest'),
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
