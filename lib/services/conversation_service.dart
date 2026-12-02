import 'package:lost_and_found/model/conversation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ConversationService {
  static final _supabase = Supabase.instance.client;

  static Future<String> getOrCreate({
    required String currentUserId,
    required String otherUserId,
    String? productId,
  }) async {
    final participantIds = [currentUserId, otherUserId]..sort();

    if (productId != null) {
      final existing = await _supabase
          .from('conversations')
          .select('id')
          .eq('product_id', productId)
          .eq('user_one', participantIds[0])
          .eq('user_two', participantIds[1])
          .maybeSingle();

      final existingId = existing?['id'] as String?;
      if (existingId != null) return existingId;
    }

    final created = await _supabase
        .from('conversations')
        .insert({
          'product_id': productId,
          'user_one': participantIds[0],
          'user_two': participantIds[1],
        })
        .select('id')
        .single();

    return created['id'] as String;
  }

  static Future<List<Conversation>> getForUser({
    required String userId,
    String? adminUserId,
  }) async {
    final rows = await _supabase
        .from('conversations')
        .select('id, product_id, user_one, user_two, created_at, updated_at')
        .or('user_one.eq.$userId,user_two.eq.$userId')
        .order('updated_at', ascending: false);

    final conversations = rows
        .map<Conversation>(
          (row) => Conversation(
            id: row['id'] as String,
            productId: row['product_id'] as String?,
            userOne: row['user_one'] as String,
            userTwo: row['user_two'] as String,
          ),
        )
        .toList();

    if (conversations.isEmpty) return conversations;

    final productIds = conversations
        .map((conversation) => conversation.productId)
        .whereType<String>()
        .toSet()
        .toList();
    final productNames = <String, String>{};
    if (productIds.isNotEmpty) {
      final products = await _supabase
          .from('products')
          .select('id, name')
          .inFilter('id', productIds);
      for (final product in products) {
        productNames[product['id'] as String] =
            product['name'] as String? ?? 'Unnamed item';
      }
    }

    final conversationIds = conversations
        .map((conversation) => conversation.id)
        .toList();
    final latestMessages = <String, Map<String, dynamic>>{};
    final messages = await _supabase
        .from('messages')
        .select('conversation_id, sender_id, created_at')
        .inFilter('conversation_id', conversationIds)
        .order('created_at', ascending: false);
    for (final message in messages) {
      final conversationId = message['conversation_id'] as String;
      latestMessages.putIfAbsent(
        conversationId,
        () => Map<String, dynamic>.from(message),
      );
    }

    final senderIds = latestMessages.values
        .map((message) => message['sender_id'] as String?)
        .whereType<String>()
        .toSet()
        .toList();
    final senderNames = <String, String>{};
    if (senderIds.isNotEmpty) {
      final senders = await _supabase
          .from('users')
          .select('id, username')
          .inFilter('id', senderIds);
      for (final sender in senders) {
        senderNames[sender['id'] as String] =
            sender['username'] as String? ?? 'Unknown user';
      }
    }

    return conversations.map((conversation) {
      final latestMessage = latestMessages[conversation.id];
      final senderId = latestMessage?['sender_id'] as String?;
      return Conversation(
        id: conversation.id,
        productId: conversation.productId,
        userOne: conversation.userOne,
        userTwo: conversation.userTwo,
        productName: conversation.productId == null
            ? 'Conversation'
            : productNames[conversation.productId] ?? 'Deleted product',
        senderName: senderId == null
            ? 'No messages yet'
            : senderNames[senderId] ?? 'Unknown user',
        isAdminMessage: senderId != null && senderId == adminUserId,
      );
    }).toList();
  }

  static Future<void> sendMessage({
    required String conversationId,
    required String senderId,
    required String body,
    String? imageUrl,
  }) async {
    await _supabase.from('messages').insert({
      'conversation_id': conversationId,
      'sender_id': senderId,
      'body': body,
      'image_url': imageUrl,
    });

    await _supabase
        .from('conversations')
        .update({'updated_at': DateTime.now().toIso8601String()})
        .eq('id', conversationId);
  }
}
