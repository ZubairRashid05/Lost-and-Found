import 'package:flutter/foundation.dart';
import 'package:lost_and_found/model/user.dart';
import 'package:lost_and_found/services/chat_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class UserService {
  static const _adminEmail = 'admin@gmail.com';
  static const _adminUsername = 'admin';
  static final _supabase = Supabase.instance.client;
  static Future<String?>? _adminUserIdFuture;

  static User? get authUser => _supabase.auth.currentUser;

  static bool get isAdmin {
    final user = authUser;
    final username = user?.userMetadata?['username'];
    return user?.email?.trim().toLowerCase() == _adminEmail &&
        username is String &&
        username.trim().toLowerCase() == _adminUsername;
  }

  static Stream<AuthState> get authChanges => _supabase.auth.onAuthStateChange;

  static UserProfile? get currentUser {
    final user = authUser;
    if (user == null) return null;

    return UserProfile(
      id: user.id,
      username: user.userMetadata?['username'] as String? ?? '',
      email: user.email ?? '',
      phone: user.phone ?? '',
    );
  }

  static Session? get currentSession => _supabase.auth.currentSession;

  static Future<String?> getAdminUserId() {
    if (isAdmin) return Future.value(authUser!.id);
    return _adminUserIdFuture ??= _loadAdminUserId();
  }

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

  static Future<UserProfile?> getUser(String userId) async {
    if (userId.trim().isEmpty) return null;

    try {
      final row = await _supabase
          .from('users')
          .select('id, username, email, is_suspended')
          .eq('id', userId.trim())
          .maybeSingle();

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

  static Future<void> setUserSuspended(String userId, bool suspended) async {
    final rows = await _supabase
        .from('users')
        .update({'is_suspended': suspended})
        .eq('id', userId)
        .select('id');
    if (rows.isEmpty) throw StateError('The account could not be updated.');
  }

  static Future<bool> isCurrentUserSuspended() async {
    final user = authUser;
    if (user == null) return false;

    final row = await _supabase
        .from('users')
        .select('is_suspended')
        .eq('id', user.id)
        .maybeSingle();

    return row?['is_suspended'] as bool? ?? false;
  }

  static Future<void> updateUsername(String username) async {
    final user = authUser;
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

  static bool isEmail(String value) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value);

  static const passwordRequirementsMessage =
      'Password must be at least 8 characters and include an uppercase letter, a lowercase letter, a number, and a symbol.';

  static bool isStrongPassword(String value) =>
      value.length >= 8 &&
      RegExp(r'[A-Z]').hasMatch(value) &&
      RegExp(r'[a-z]').hasMatch(value) &&
      RegExp(r'[0-9]').hasMatch(value) &&
      RegExp(r'[^A-Za-z0-9]').hasMatch(value);

  static String friendlyAuthError(
    Object error, {
    String fallback = 'Something went wrong. Please try again.',
  }) {
    if (error is FunctionException) {
      if (error.status == 429) {
        return 'Too many attempts. Please wait and try again.';
      }
      if (error.status == 401) {
        return 'Username/email or password is incorrect.';
      }
      return fallback;
    }
    if (error is! AuthException) return fallback;

    final code = (error.code ?? '').toLowerCase();
    final message = error.message.toLowerCase();
    if (code.contains('rate') || code.contains('too_many')) {
      return 'Too many attempts. Please wait and try again.';
    }
    if (code.contains('invalid_credentials') ||
        message.contains('invalid login credentials') ||
        message.contains('incorrect username or password')) {
      return 'Username/email or password is incorrect.';
    }
    if (code.contains('user_already_exists') ||
        message.contains('already registered') ||
        message.contains('already exists')) {
      return 'An account with this email already exists.';
    }
    if (code.contains('weak_password') ||
        message.contains('password should') ||
        message.contains('password must')) {
      return passwordRequirementsMessage;
    }
    if (code.contains('otp') ||
        message.contains('otp') ||
        message.contains('token') ||
        message.contains('expired')) {
      return 'The verification code is invalid or expired.';
    }
    if (code.contains('email') &&
        (message.contains('send') || message.contains('smtp'))) {
      return 'We couldn’t send the verification email. Please try again later.';
    }
    return fallback;
  }

  static Future<void> signInWithUsername(
    String username,
    String password,
  ) async {
    try {
      final result = await _supabase.functions.invoke(
        'username-login',
        body: {'username': username, 'password': password},
      );
      final data = result.data;
      final refreshToken = data is Map ? data['refresh_token'] : null;
      if (refreshToken is! String) throw const AuthException('Sign-in failed.');
      await _supabase.auth.setSession(refreshToken);
    } on FunctionException catch (error) {
      if (error.status == 429) {
        throw const AuthException('Too many attempts. Try again later.');
      }
      if (error.status == 401) {
        throw const AuthException('Incorrect username or password.');
      }
      throw const AuthException('Sign-in is temporarily unavailable.');
    }
  }

  static Future<AuthResponse> verifyEmailOtp(
    String email,
    String code, {
    required OtpType type,
  }) => _supabase.auth.verifyOTP(email: email, token: code, type: type);

  static Future<void> requestPasswordReset(String email) async {
    await _supabase.auth.resetPasswordForEmail(email);
  }

  static Future<void> updateEmail(String email) async {
    await _supabase.auth.updateUser(UserAttributes(email: email));
  }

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

  static Future<void> refreshAccount() async {
    if (currentSession != null) await _supabase.auth.refreshSession();
  }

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

  static Future<void> signOut() async {
    await _supabase.auth.signOut();
    _adminUserIdFuture = null;
    await ChatService.clear();
  }

  static Future<void> signOutAllDevices() async {
    await _supabase.auth.signOut(scope: SignOutScope.global);
    _adminUserIdFuture = null;
    await ChatService.clear();
  }
}
