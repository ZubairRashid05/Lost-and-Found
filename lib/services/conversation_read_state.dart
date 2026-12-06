import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Class that saves when each chat was read
class ConversationReadState {
  ConversationReadState._(this._preferences);

  // SharedPreferences variable for saving read times on this device
  final SharedPreferences _preferences;
  // ValueNotifier variable for telling the inbox to refresh its unread dots
  static final changes = ValueNotifier<int>(0);

  static Future<ConversationReadState> load() async {
    return ConversationReadState._(await SharedPreferences.getInstance());
  }

  // Function to make a key for the user and chat
  String _key(String userId, String conversationId) =>
      'conversation_read_${userId}_$conversationId';

  // Function to check for unread replies
  bool hasUnread(
    String userId,
    String conversationId,
    DateTime? latestIncoming,
  ) {
    // There is nothing unread if there are no replies
    if (latestIncoming == null) return false;
    // Integer variable for when this user last read the chat
    final lastRead = _preferences.getInt(_key(userId, conversationId));
    return lastRead == null || latestIncoming.microsecondsSinceEpoch > lastRead;
  }

  // Function to save when the latest reply was read
  Future<void> markRead(
    String userId,
    String conversationId,
    DateTime latestIncoming,
  ) async {
    // Skip if the reply was already marked as read
    if (!hasUnread(userId, conversationId, latestIncoming)) return;

    // Future variable for checking if the read time was saved
    final write = _preferences.setInt(
      _key(userId, conversationId),
      latestIncoming.microsecondsSinceEpoch,
    );
    changes.value++;
    // Show an error if saving the read time fails
    if (!await write) {
      throw StateError('Could not save conversation read state.');
    }
  }
}
