import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:lost_and_found/model/user.dart';
import 'package:lost_and_found/services/chat_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Class that handles sign-in and account changes
class UserService {
  static const connectionErrorMessage =
      'Couldn’t connect. Check your Wi-Fi or mobile data and try again.';

  static bool isConnectionError(Object error) =>
      error is SocketException ||
      error is TimeoutException ||
      (error is AuthRetryableFetchException && error.statusCode == null);

  static const _adminEmail = 'admin@gmail.com';
  static const _adminUsername = 'admin';
  static final _supabase = Supabase.instance.client;
  // Future variable for sharing the admin Id lookup
  static Future<String?>? _adminUserIdFuture;

  static User? get authUser => _supabase.auth.currentUser;

  // Function to check the admin email and username
  static bool get isAdmin {
    final user = authUser;
    // Dynamic variable for the username saved on the account
    final username = user?.userMetadata?['username'];
    return user?.email?.trim().toLowerCase() == _adminEmail &&
        username is String &&
        username.trim().toLowerCase() == _adminUsername;
  }

  static Stream<AuthState> get authChanges => _supabase.auth.onAuthStateChange;

  static UserProfile? get currentUser {
    // User variable for the signed-in account
    final user = authUser;
    // Return no profile if nobody is signed in
    if (user == null) return null;

    return UserProfile(
      id: user.id,
      username: user.userMetadata?['username'] as String? ?? '',
      email: user.email ?? '',
    );
  }

  static Session? get currentSession => _supabase.auth.currentSession;

  // Function to get the admin Id for chat labels
  static Future<String?> getAdminUserId() {
    // Use the signed-in Id if the user is the admin
    if (isAdmin) return Future.value(authUser!.id);
    return _adminUserIdFuture ??= _loadAdminUserId();
  }

  // Function to find the admin by email and username
  static Future<String?> _loadAdminUserId() async {
    try {
      final admin = await _supabase
          .from('users')
          .select('id')
          .eq('email', _adminEmail)
          .eq('username', _adminUsername)
          .maybeSingle();
      return admin?['id'] as String?;
    } catch (error) {
      _adminUserIdFuture = null;
      debugPrint('Could not load admin ID: $error');
      return null;
    }
  }

  // Function to load accounts for the admin
  static Future<List<UserProfile>> getAllUsers() async {
    final rows = await _supabase
        .from('users')
        .select('id, username, email, is_suspended')
        .order('username');

    return rows
        .map<UserProfile>(
          (row) => UserProfile.fromMap(Map<String, dynamic>.from(row)),
        )
        .toList();
  }

  // Function to look up a profile for a specific user
  static Future<UserProfile?> getUser(String userId) async {
    // Skip the database lookup if the user ID is blank
    if (userId.trim().isEmpty) return null;

    try {
      final row = await _supabase
          .from('users')
          .select('id, username, email, is_suspended')
          .eq('id', userId.trim())
          .maybeSingle();

      // Return no profile when the query finds no matching user
      if (row == null) {
        debugPrint('No user profile found for id: ${userId.trim()}');
        return null;
      }

      final profile = UserProfile.fromMap(Map<String, dynamic>.from(row));
      debugPrint('Loaded profile: ${profile.id} (${profile.username})');
      return profile;
    } catch (error, stackTrace) {
      debugPrint('Could not load user $userId: $error');
      debugPrintStack(stackTrace: stackTrace);
      return null;
    }
  }

  // Function to update whether a user account is suspended
  static Future<void> setUserSuspended(String userId, bool suspended) async {
    final rows = await _supabase
        .from('users')
        .update({'is_suspended': suspended})
        .eq('id', userId)
        .select('id');
    // Show an error if no account was changed
    if (rows.isEmpty) throw StateError('The account could not be updated.');
  }

  // Function to check whether the signed-in account has been suspended
  static Future<bool> isCurrentUserSuspended() async {
    final user = authUser;
    // Return false if the user is signed out
    if (user == null) return false;

    final row = await _supabase
        .from('users')
        .select('is_suspended')
        .eq('id', user.id)
        .maybeSingle();

    return row?['is_suspended'] as bool? ?? false;
  }

  // Function to update the username on the account, profile, and posts
  static Future<void> updateUsername(String username) async {
    final user = authUser;
    // Skip the update if the user is signed out
    if (user == null) return;

    await _supabase.auth.updateUser(
      UserAttributes(data: {'username': username}),
    );
    await _supabase
        .from('users')
        .update({'username': username})
        .eq('id', user.id);
    await _supabase
        .from('products')
        .update({'user_name': username})
        .eq('user_id', user.id);
  }

  // Function to check whether the email has a valid domain format
  static bool isEmail(String value) => RegExp(
    r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@(?:[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)+[A-Za-z]{2,}$",
  ).hasMatch(value.trim());

  static const passwordRequirementsMessage =
      'Password must be at least 8 characters and include an uppercase letter, a lowercase letter, a number, and a symbol.';

  // Function to check the password rules
  static bool isStrongPassword(String value) =>
      value.length >= 8 &&
      RegExp(r'[A-Z]').hasMatch(value) &&
      RegExp(r'[a-z]').hasMatch(value) &&
      RegExp(r'[0-9]').hasMatch(value) &&
      RegExp(r'[^A-Za-z0-9]').hasMatch(value);

  // Function to turn sign-in and code errors into plain messages
  static String friendlyAuthError(
    Object error, {
    String fallback = 'Something went wrong. Please try again.',
  }) {
    if (isConnectionError(error)) return connectionErrorMessage;

    // Check the error from the sign-in function
    if (error is FunctionException) {
      // Ask the user to wait if there were too many tries
      if (error.status == 429) {
        return 'Too many attempts. Please wait and try again.';
      }
      // Show the sign-in error when the function rejects the credentials
      if (error.status == 401) {
        return 'Username/email or password is incorrect.';
      }
      return fallback;
    }
    // Use the default message for other errors
    if (error is! AuthException) return fallback;

    // String variable for the error code in lowercase
    final code = (error.code ?? '').toLowerCase();
    final message = error.message.toLowerCase();
    if (_isSuspensionError(code) || _isSuspensionError(message)) {
      return 'Your account has been suspended.';
    }
    // Handle Auth rate limits by asking the user to wait
    if (code.contains('rate') || code.contains('too_many')) {
      return 'Too many attempts. Please wait and try again.';
    }
    // Show an error for wrong login details
    if (code.contains('invalid_credentials') ||
        message.contains('invalid login credentials') ||
        message.contains('incorrect username or password')) {
      return 'Username/email or password is incorrect.';
    }
    // Tell the user if the email is taken
    if (code == 'email_exists' ||
        code.contains('user_already_exists') ||
        message.contains('already registered') ||
        message.contains('already exists')) {
      return 'An account with this email already exists.';
    }
    // Show the password rules if the password is too weak
    if (code.contains('weak_password') ||
        message.contains('password should') ||
        message.contains('password must')) {
      return passwordRequirementsMessage;
    }
    // Treat expired or invalid one-time codes as verification errors
    if (code.contains('otp') ||
        message.contains('otp') ||
        message.contains('token') ||
        message.contains('expired')) {
      return 'The verification code is invalid or expired.';
    }
    // Say when the email could not be sent
    if (code.contains('email') &&
        (message.contains('send') || message.contains('smtp'))) {
      return 'We couldn’t send the verification email. Please try again later.';
    }
    return fallback;
  }

  static bool _isSuspensionError(Object? details) {
    if (details is Map) {
      return ['code', 'error_code', 'error', 'message', 'msg']
          .any((key) => _isSuspensionError(details[key]));
    }
    if (details is! String) return false;
    final message = details.toLowerCase();
    return message.contains('account_suspended') ||
        message.contains('user_banned') ||
        message.contains('user is banned') ||
        message.contains('suspended');
  }

  // Function to sign in with the entered login details
  static Future<void> signInWithUsername(
    String username,
    String password,
  ) async {
    try {
      final result = await _supabase.functions.invoke(
        'username-login',
        body: {'username': username, 'password': password},
      );
      // Dynamic variable for the reply that may contain a refresh token
      final data = result.data;
      if (_isSuspensionError(data)) {
        throw const AuthException('Your account has been suspended.');
      }
      final refreshToken = data is Map ? data['refresh_token'] : null;
      // Use the returned refresh token to start a Supabase session
      // Stop sign-in if there is no refresh token
      if (refreshToken is! String) throw const AuthException('Sign-in failed.');
      await _supabase.auth.setSession(refreshToken);
    } on FunctionException catch (error) {
      if (_isSuspensionError(error.details)) {
        throw const AuthException('Your account has been suspended.');
      }
      // Show a wait message for too many tries
      if (error.status == 429) {
        throw const AuthException('Too many attempts. Try again later.');
      }
      // Turn a rejected sign-in into a message about incorrect credentials
      if (error.status == 401) {
        throw const AuthException('Incorrect username or password.');
      }
      throw const AuthException('Sign-in is temporarily unavailable.');
    }
  }

  // Function to check an email code
  static Future<AuthResponse> verifyEmailOtp(
    String email,
    String code, {
    required OtpType type,
  }) => _supabase.auth.verifyOTP(email: email, token: code, type: type);

  // Function to ask Supabase to send a password reset email
  static Future<void> requestPasswordReset(String email) async {
    await _supabase.auth.resetPasswordForEmail(email);
  }

  // Function to ask Supabase to start the email change
  static Future<void> updateEmail(String email) async {
    await _supabase.auth.updateUser(UserAttributes(email: email));
  }

  // Function to save a new password using the current one if given
  static Future<void> updatePassword({
    String? currentPassword,
    required String newPassword,
    String? verificationCode,
  }) async {
    await _supabase.auth.updateUser(
      UserAttributes(
        currentPassword: currentPassword,
        password: newPassword,
        nonce: verificationCode,
      ),
    );
  }

  // Function to refresh the signed-in account details
  static Future<void> refreshAccount() async {
    // Only refresh when there is a saved session to reload
    if (currentSession != null) await _supabase.auth.refreshSession();
  }

  // Function to sign up with an email, password, and username
  static Future<AuthResponse> createUser({
    required String email,
    required String username,
    required String password,
  }) {
    return _supabase.auth.signUp(
      email: email,
      password: password,
      data: {'username': username},
    );
  }

  // Function to sign out and stop watching chats
  static Future<void> signOut() async {
    await _supabase.auth.signOut();
    _adminUserIdFuture = null;
    await ChatService.clear();
  }

  // Function to sign out everywhere and clear cached chats
  static Future<void> signOutAllDevices() async {
    await _supabase.auth.signOut(scope: SignOutScope.global);
    _adminUserIdFuture = null;
    await ChatService.clear();
  }
}
