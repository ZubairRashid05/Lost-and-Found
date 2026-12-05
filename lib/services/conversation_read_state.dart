import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ConversationReadState {
  ConversationReadState._(this._preferences);

  final SharedPreferences _preferences;
  static final changes = ValueNotifier<int>(0);

  static Future<ConversationReadState> load() async {
    return ConversationReadState._(await SharedPreferences.getInstance());
  }

  String _key(String userId, String conversationId) =>
      'conversation_read_${userId}_$conversationId';

  bool hasUnread(
    String userId,
    String conversationId,
    DateTime? latestIncoming,
  ) {
    if (latestIncoming == null) return false;
    final lastRead = _preferences.getInt(_key(userId, conversationId));
    return lastRead == null || latestIncoming.microsecondsSinceEpoch > lastRead;
  }

  Future<void> markRead(
    String userId,
    String conversationId,
    DateTime latestIncoming,
  ) async {
    if (!hasUnread(userId, conversationId, latestIncoming)) return;

    // SharedPreferences updates its in-memory value before writing to disk.
    final write = _preferences.setInt(
      _key(userId, conversationId),
      latestIncoming.microsecondsSinceEpoch,
    );
    changes.value++;
    if (!await write) {
      throw StateError('Could not save conversation read state.');
    }
  }
}
