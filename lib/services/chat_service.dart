import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

class ChatService {
  static final _supabase = Supabase.instance.client;
  static final Map<String, List<Map<String, dynamic>>> _cache = {};
  static final Map<String, StreamController<List<Map<String, dynamic>>>>
  _controllers = {};
  static final Map<String, StreamSubscription<List<Map<String, dynamic>>>>
  _subscriptions = {};

  static Stream<List<Map<String, dynamic>>> watch(String conversationId) {
    final existingController = _controllers[conversationId];
    if (existingController != null) return existingController.stream;

    final controller = StreamController<List<Map<String, dynamic>>>.broadcast();
    _controllers[conversationId] = controller;

    final stream = _supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true);

    _subscriptions[conversationId] = stream.listen(
      (rows) {
        final messages = rows.map(Map<String, dynamic>.from).toList()
          ..sort((a, b) {
            final first = DateTime.parse(a['created_at'] as String);
            final second = DateTime.parse(b['created_at'] as String);
            return first.compareTo(second);
          });

        _cache[conversationId] = messages;
        if (!controller.isClosed) {
          controller.add(List.unmodifiable(messages));
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!controller.isClosed) {
          controller.addError(error, stackTrace);
        }
      },
    );

    return controller.stream;
  }

  static List<Map<String, dynamic>>? cachedMessages(String conversationId) {
    final messages = _cache[conversationId];
    if (messages == null) return null;
    return List.unmodifiable(messages);
  }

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
