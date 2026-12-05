import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lost_and_found/app_routes.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class Settings extends StatefulWidget {
  const Settings({super.key});

  @override
  State<Settings> createState() => _SettingsState();
}

class _SettingsState extends State<Settings> {
  final _username = TextEditingController(
    text: UserService.currentUser?.username,
  );
  final _email = TextEditingController(text: UserService.authUser?.email);
  final _emailCode = TextEditingController();
  final _oldEmailCode = TextEditingController();
  final _currentPassword = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  late final StreamSubscription<AuthState> _authSubscription;
  String? _pendingEmail;
  bool _saving = false;
  bool _editingPassword = false;
  bool _obscureCurrentPassword = true;
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void initState() {
    super.initState();
    _authSubscription = UserService.authChanges.listen((_) {
      if (!mounted) return;
      final email = UserService.authUser?.email ?? '';
      if (_pendingEmail == null) _email.text = email;
      setState(() {});
    });
  }

  @override
  void dispose() {
    unawaited(_authSubscription.cancel());
    for (final controller in [
      _username,
      _email,
      _emailCode,
      _oldEmailCode,
      _currentPassword,
      _password,
      _confirmPassword,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _save(Future<void> Function() action) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await action();
    } on AuthException catch (error) {
      _message(
        error.code == 'reauthentication_needed'
            ? 'Verify your identity before changing this setting.'
            : UserService.friendlyAuthError(
                error,
                fallback: 'We couldn’t save your changes. Please try again.',
              ),
      );
    } catch (_) {
      _message('Could not save your changes. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveChanges() async {
    final user = UserService.authUser;
    if (user == null) return;
    final username = _username.text.trim();
    final email = _email.text.trim().toLowerCase();
    final changeUsername =
        !UserService.isAdmin && username != UserService.currentUser?.username;
    final changeEmail =
        !UserService.isAdmin &&
        email != (user.email ?? '').trim().toLowerCase();
    final changePassword =
        _editingPassword &&
        (_password.text.isNotEmpty ||
            _confirmPassword.text.isNotEmpty ||
            _currentPassword.text.isNotEmpty);
    if (changeUsername && username.isEmpty) {
      _message('Username cannot be empty.');
      return;
    }
    if (changeEmail && !UserService.isEmail(email)) {
      _message('Enter a valid email address.');
      return;
    }
    if (changePassword && !UserService.isStrongPassword(_password.text)) {
      _message(UserService.passwordRequirementsMessage);
      return;
    }
    if (changePassword && _password.text != _confirmPassword.text) {
      _message('New password and confirmation do not match.');
      return;
    }
    if (!changeUsername && !changeEmail && !changePassword) return;

    await _save(() async {
      if (changePassword) {
        await UserService.updatePassword(
          currentPassword: _currentPassword.text.isEmpty
              ? null
              : _currentPassword.text,
          newPassword: _password.text,
        );
        TextInput.finishAutofillContext(shouldSave: true);
        _clearPasswordFields();
        if (mounted) setState(() => _editingPassword = false);
      }
      if (changeUsername) await UserService.updateUsername(username);
      if (changeEmail) {
        await UserService.updateEmail(email);
        if (mounted) {
          setState(() => _pendingEmail = email);
          _message(
            'Enter the code sent to the new email. If secure email change is enabled, enter the old-email code too.',
          );
        }
        return;
      }
      _message('Changes saved.');
    });
  }

  Future<void> _verifyEmailChange() async {
    final pending = _pendingEmail;
    if (pending == null) return;
    final newCode = _emailCode.text.trim();
    final oldCode = _oldEmailCode.text.trim();
    if (newCode.isEmpty || !RegExp(r'^\d+$').hasMatch(newCode)) {
      _message('Enter the numeric verification code sent to the new email.');
      return;
    }
    await _save(() async {
      final oldEmail = UserService.authUser?.email;
      if (oldCode.isNotEmpty && oldEmail != null) {
        await UserService.verifyEmailOtp(
          oldEmail,
          oldCode,
          type: OtpType.emailChange,
        );
      }
      await UserService.verifyEmailOtp(
        pending,
        newCode,
        type: OtpType.emailChange,
      );
      if (!mounted) return;
      setState(() => _pendingEmail = null);
      _emailCode.clear();
      _oldEmailCode.clear();
      _email.text = UserService.authUser?.email ?? pending;
      _message('Email address updated.');
    });
  }

  void _clearPasswordFields() {
    _currentPassword.clear();
    _password.clear();
    _confirmPassword.clear();
  }

  Future<void> _signOut() async {
    await _save(() async {
      await UserService.signOut();
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.login,
          (_) => false,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final enabled = !_saving && UserService.authUser != null;
    final pending = _pendingEmail;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile Settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            TextFormField(
              controller: _username,
              enabled: enabled && !UserService.isAdmin,
              decoration: const InputDecoration(
                labelText: 'Username',
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              enabled: enabled && !UserService.isAdmin && pending == null,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'Email',
                prefixIcon: const Icon(Icons.email),
                helperText: pending == null
                    ? null
                    : 'Awaiting verification for $pending',
              ),
            ),
            if (pending != null) ...[
              const SizedBox(height: 8),
              TextFormField(
                controller: _emailCode,
                enabled: enabled,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'New email verification code',
                  helperText: 'Enter the code from the new email. A separate current-email code may also be required.',
                ),
              ),
              TextFormField(
                controller: _oldEmailCode,
                enabled: enabled,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Current email code (if requested)',
                ),
              ),
              OutlinedButton(
                onPressed: enabled ? _verifyEmailChange : null,
                child: const Text('Verify email change'),
              ),
            ],
            const SizedBox(height: 16),
            TextFormField(
              initialValue: '******',
              enabled: enabled,
              readOnly: true,
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock),
                suffixIcon: IconButton(
                  onPressed: enabled
                      ? () =>
                            setState(() => _editingPassword = !_editingPassword)
                      : null,
                  icon: Icon(
                    _editingPassword ? Icons.expand_less : Icons.edit_outlined,
                  ),
                ),
              ),
            ),
            if (_editingPassword)
              AutofillGroup(
                child: Column(
                  children: [
                    _passwordField(
                      _currentPassword,
                      'Current password',
                      enabled,
                      _obscureCurrentPassword,
                      const [AutofillHints.password],
                      () => setState(
                        () =>
                            _obscureCurrentPassword = !_obscureCurrentPassword,
                      ),
                    ),
                    _passwordField(
                      _password,
                      'New password',
                      enabled,
                      _obscureNewPassword,
                      const [AutofillHints.newPassword],
                      () => setState(
                        () => _obscureNewPassword = !_obscureNewPassword,
                      ),
                    ),
                    _passwordField(
                      _confirmPassword,
                      'Confirm new password',
                      enabled,
                      _obscureConfirmPassword,
                      const [AutofillHints.newPassword],
                      () => setState(
                        () =>
                            _obscureConfirmPassword = !_obscureConfirmPassword,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 30),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: enabled ? _saveChanges : null,
                    child: _saving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save changes'),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: ElevatedButton(
                    onPressed: enabled ? _signOut : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                    ),
                    child: const Text(
                      'Logout',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _passwordField(
    TextEditingController controller,
    String label,
    bool enabled,
    bool obscureText,
    Iterable<String> autofillHints,
    VoidCallback onToggleVisibility,
  ) => TextField(
    controller: controller,
    enabled: enabled,
    obscureText: obscureText,
    autofillHints: autofillHints,
    enableSuggestions: false,
    autocorrect: false,
    decoration: InputDecoration(
      labelText: label,
      suffixIcon: IconButton(
        tooltip: obscureText ? 'Show password' : 'Hide password',
        onPressed: enabled ? onToggleVisibility : null,
        icon: Icon(
          obscureText
              ? Icons.visibility_outlined
              : Icons.visibility_off_outlined,
        ),
      ),
    ),
  );
}
