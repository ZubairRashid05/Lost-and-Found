import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lost_and_found/app_routes.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Class that shows account settings
class Settings extends StatefulWidget {
  const Settings({super.key});

  @override
  State<Settings> createState() => _SettingsState();
}

class _SettingsState extends State<Settings> {
  // TextEditingController variable for the username field
  final _username = TextEditingController(
    text: UserService.currentUser?.username,
  );
  final _email = TextEditingController(text: UserService.authUser?.email);
  // TextEditingController variable for the code field for the new email
  final _emailCode = TextEditingController();
  final _oldEmailCode = TextEditingController();
  // TextEditingController variable for the current password field
  final _currentPassword = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  // StreamSubscription variable for watching for account changes
  late final StreamSubscription<AuthState> _authSubscription;
  // String variable for the new email waiting for a code
  String? _pendingEmail;
  // Boolean variable for whether a save is running
  bool _saving = false;
  // Boolean variable for whether the password fields are open
  bool _editingPassword = false;
  // Boolean variable for whether to hide the current password
  bool _obscureCurrentPassword = true;
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;

  // Function to refresh the email when it changes
  @override
  void initState() {
    super.initState();
    _authSubscription = UserService.authChanges.listen((_) {
      if (!mounted) return;
      final email = UserService.authUser?.email ?? '';
      // Keep the new email in the field while waiting for a code
      if (_pendingEmail == null) _email.text = email;
      setState(() {});
    });
  }

  // Function to clean up when settings closes
  @override
  void dispose() {
    unawaited(_authSubscription.cancel());
    // Release each text controller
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

  // Function to run one save at a time
  Future<void> _save(Future<void> Function() action) async {
    // Skip the action if another save is already running
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await action();
    } on AuthException catch (error) {
      _message(
        UserService.isConnectionError(error)
            ? UserService.connectionErrorMessage
            : error.code == 'reauthentication_needed'
            ? 'Verify your identity before changing this setting.'
            : UserService.friendlyAuthError(
                error,
                fallback: 'We couldn’t save your changes. Please try again.',
              ),
      );
    } catch (error) {
      _message(
        UserService.isConnectionError(error)
            ? UserService.connectionErrorMessage
            : 'Could not save your changes. Please try again.',
      );
    } finally {
      // Turn the controls back on if settings is open
      if (mounted) setState(() => _saving = false);
    }
  }

  // Function to check and save account changes
  Future<void> _saveChanges() async {
    final user = UserService.authUser;
    // Stop if the user has no active account session
    if (user == null) return;
    // String variable for the username with spaces trimmed
    final username = _username.text.trim();
    final email = _email.text.trim().toLowerCase();
    // Boolean variable for whether a regular user's username changed
    final changeUsername =
        !UserService.isAdmin && username != UserService.currentUser?.username;
    // Boolean variable for whether a regular user's email changed
    final changeEmail =
        !UserService.isAdmin &&
        email != (user.email ?? '').trim().toLowerCase();
    // Boolean variable for whether the user wants to change the password
    final changePassword =
        _editingPassword &&
        (_password.text.isNotEmpty ||
            _confirmPassword.text.isNotEmpty ||
            _currentPassword.text.isNotEmpty);
    // Require a name when the user changes their username
    if (changeUsername && username.isEmpty) {
      _message('Username cannot be empty.');
      return;
    }
    // Check the email format only if it changed
    if (changeEmail && !UserService.isEmail(email)) {
      _message('Enter a valid email address.');
      return;
    }
    // Require the new password to follow the app's rules
    if (changePassword && !UserService.isStrongPassword(_password.text)) {
      _message(UserService.passwordRequirementsMessage);
      return;
    }
    // Ask again if the passwords differ
    if (changePassword && _password.text != _confirmPassword.text) {
      _message('New password and confirmation do not match.');
      return;
    }
    // Skip saving if nothing changed
    if (!changeUsername && !changeEmail && !changePassword) return;

    await _save(() async {
      // Update the password first when a new one was entered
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
      // Send the username update only if the name changed
      if (changeUsername) await UserService.updateUsername(username);
      // Send a code before changing the email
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

  // Function to verify the email change codes
  Future<void> _verifyEmailChange() async {
    final pending = _pendingEmail;
    // Stop if there is no new email to verify
    if (pending == null) return;
    // String variable for the new email code with spaces trimmed
    final newCode = _emailCode.text.trim();
    final oldCode = _oldEmailCode.text.trim();
    // Require the new email code to contain digits only
    if (newCode.isEmpty || !RegExp(r'^\d+$').hasMatch(newCode)) {
      _message('Enter the numeric verification code sent to the new email.');
      return;
    }
    await _save(() async {
      final oldEmail = UserService.authUser?.email;
      // Check the old email code first if one was entered
      if (oldCode.isNotEmpty && oldEmail != null) {
        await UserService.verifyEmailOtp(
          oldEmail,
          oldCode,
          type: OtpType.emailChange,
        );
      }
      // Verify the new email address with its code
      await UserService.verifyEmailOtp(
        pending,
        newCode,
        type: OtpType.emailChange,
      );
      // Skip the update if settings closed during verification
      if (!mounted) return;
      // Clear the pending email and reset the verification fields
      setState(() => _pendingEmail = null);
      _emailCode.clear();
      _oldEmailCode.clear();
      _email.text = UserService.authUser?.email ?? pending;
      _message('Email address updated.');
    });
  }

  // Function to clear the password fields
  void _clearPasswordFields() {
    _currentPassword.clear();
    _password.clear();
    _confirmPassword.clear();
  }

  // Function to sign out and return to the login page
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

  // Function to show settings and email verification
  @override
  Widget build(BuildContext context) {
    // Boolean variable for whether the signed-in user can edit right now
    final enabled = !_saving && UserService.authUser != null;
    final pending = _pendingEmail;
    // Scaffold widget for the settings screen
    return Scaffold(
      // AppBar widget for the Profile Settings title
      appBar: AppBar(title: const Text('Profile Settings')),
      // SafeArea widget to keep the settings fields clear of system bars
      body: SafeArea(
        // ListView widget to stack and scroll the settings fields
        child: ListView(
          // Space around the settings form
          padding: const EdgeInsets.all(24),
          children: [
            TextFormField(
              controller: _username,
              // Disable username editing for admins and during a save
              enabled: enabled && !UserService.isAdmin,
              decoration: const InputDecoration(
                labelText: 'Username',
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              // Disable email editing for admins or while a code is pending
              enabled: enabled && !UserService.isAdmin && pending == null,
              // Use the email keyboard for the address
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'Email',
                prefixIcon: const Icon(Icons.email),
                // Show which new email is waiting for a code
                helperText: pending == null
                    ? null
                    : 'Awaiting verification for $pending',
              ),
            ),
            // Show the code fields while waiting for confirmation
            if (pending != null) ...[
              const SizedBox(height: 8),
              TextFormField(
                controller: _emailCode,
                enabled: enabled,
                // Use the number keyboard for the new email code
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'New email verification code',
                  helperText: 'Enter the code from the new email. A separate current-email code may also be required.',
                ),
              ),
              TextFormField(
                controller: _oldEmailCode,
                enabled: enabled,
                // Use the number keyboard for the current email code
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Current email code (if requested)',
                ),
              ),
              OutlinedButton(
                // Check the entered codes when Verify is tapped
                onPressed: enabled ? _verifyEmailChange : null,
                child: const Text('Verify email change'),
              ),
            ],
            const SizedBox(height: 16),
            TextFormField(
              // Use a fixed password mask for the collapsed field
              initialValue: '******',
              enabled: enabled,
              readOnly: true,
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock),
                suffixIcon: IconButton(
                  // Open or close the password fields using the edit button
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
            // Show password fields only when editing
            if (_editingPassword)
              AutofillGroup(
                // Column widget to put each password field on its own line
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
            // Space between the settings fields and the action buttons
            const SizedBox(height: 30),
            // Row widget for Save changes and Logout
            Row(
              children: [
                // Let the save button take one share of the row
                Expanded(
                  child: OutlinedButton(
                    // Check and save the form when Save changes is tapped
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
                // Space between the save and logout buttons
                const SizedBox(width: 15),
                // Let the logout button take the other share of the row
                Expanded(
                  child: ElevatedButton(
                    // End the session when Logout is tapped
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

  // Function to build a password field with a show button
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
    // Pass along the hints for the current or new password
    autofillHints: autofillHints,
    // Turn off suggestions and autocorrect for password text
    enableSuggestions: false,
    autocorrect: false,
    decoration: InputDecoration(
      labelText: label,
      suffixIcon: IconButton(
        tooltip: obscureText ? 'Show password' : 'Hide password',
        // Show or hide the password only when editing is enabled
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
