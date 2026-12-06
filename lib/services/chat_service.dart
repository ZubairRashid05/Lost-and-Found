import 'dart:async';

import 'package:lost_and_found/model/message.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Class that shares live messages and keeps a copy
class ChatService {
  static final _supabase = Supabase.instance.client;
  // Map variable for saved messages for each chat
  static final Map<String, List<Message>> _cache = {};
  // Map variable for message stream controllers by chat Id
  static final Map<String, StreamController<List<Message>>> _controllers = {};
  static final Map<String, StreamSubscription<List<Map<String, dynamic>>>>
  _subscriptions = {};

  // Function to watch messages in a chat
  static Stream<List<Message>> watch(String conversationId) {
    // StreamController variable for the controller if the chat is already open
    final existingController = _controllers[conversationId];
    if (existingController != null) return existingController.stream;

    // StreamController variable for sending updates to more than one listener
    final controller = StreamController<List<Message>>.broadcast();
    _controllers[conversationId] = controller;

    // SupabaseStreamBuilder variable for live messages for this chat
    final stream = _supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: false);

    // Save and send each message update
    _subscriptions[conversationId] = stream.listen(
      (rows) {
        // List variable for messages sorted oldest first
        final messages =
            rows
                .map((row) => Message.fromMap(Map<String, dynamic>.from(row)))
                .toList()
              ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

        // Keep a copy for when the chat opens again
        _cache[conversationId] = messages;
        // Send the list if the stream is open
        if (!controller.isClosed) {
          controller.add(List.unmodifiable(messages));
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        // Send the error if the stream is open
        if (!controller.isClosed) {
          controller.addError(error, stackTrace);
        }
      },
    );

    return controller.stream;
  }

  // Function to get the saved messages
  static List<Message>? cachedMessages(String conversationId) {
    final messages = _cache[conversationId];
    // Return no cached result if the chat has never loaded
    if (messages == null) return null;
    return List.unmodifiable(messages);
  }

  // Function to stop watching chats and clear saved messages
  static Future<void> clear() async {
    await Future.wait(
      _subscriptions.values.map((subscription) {
        return subscription.cancel();
      }),
    );
    await Future.wait(
      _controllers.values.map((controller) {
        return controller.close();
      }),
    );

    _subscriptions.clear();
    _controllers.clear();
    _cache.clear();
  }
}
