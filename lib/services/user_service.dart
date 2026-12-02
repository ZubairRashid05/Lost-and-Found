import 'package:flutter/foundation.dart';
import 'package:lost_and_found/model/user.dart';
import 'package:lost_and_found/services/chat_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class UserService {
  static const adminEmail = 'admin@gmail.com';
  static const adminUsername = 'admin';

  static final _supabase = Supabase.instance.client;
  static Future<String?>? _adminUserIdFuture;

  static User? get authUser => _supabase.auth.currentUser;

  static bool get isAdmin {
    final user = authUser;
    final email = user?.email?.trim().toLowerCase();
    final username = user?.userMetadata?['username'] as String?;

    return email == adminEmail &&
        username?.trim().toLowerCase() == adminUsername;
  }

  static bool isAdminProfile(UserProfile user) {
    return user.email.trim().toLowerCase() == adminEmail &&
        user.username.trim().toLowerCase() == adminUsername;
  }

  static UserProfile? get currentUser {
    final user = authUser;
    if (user == null) return null;

    return UserProfile(
      id: user.id,
      username: user.userMetadata?['username'] as String? ?? '',
      email: user.email ?? '',
    );
  }

  static Session? get currentSession => _supabase.auth.currentSession;

  static Future<String?> getAdminUserId() {
    return _adminUserIdFuture ??= _loadAdminUserId();
  }

  static Future<String?> _loadAdminUserId() async {
    try {
      final rows = await _supabase
          .from('users')
          .select('id')
          .eq('email', adminEmail)
          .eq('username', adminUsername);

      if (rows.isEmpty) return null;
      return rows.first['id'] as String;
    } catch (error) {
      debugPrint('Could not load admin profiles: $error');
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
    await _supabase
        .from('users')
        .update({'is_suspended': suspended})
        .eq('id', userId);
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

    final response = await _supabase.auth.updateUser(
      UserAttributes(data: {'username': username}),
    );

    if (response.user != null) {
      await _supabase
          .from('users')
          .update({'username': username})
          .eq('id', response.user!.id);
    }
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
