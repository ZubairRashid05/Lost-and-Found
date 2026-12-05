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
        .select(
          'id, product_id, user_one, user_two, created_at, '
          'product_deleted, deleted_product_name',
        )
        .or('user_one.eq.$userId,user_two.eq.$userId');

    final conversations = rows
        .map<Conversation>(
          (row) => Conversation(
            id: row['id'] as String,
            productId: row['product_id'] as String?,
            userOne: row['user_one'] as String,
            userTwo: row['user_two'] as String,
            createdAt: DateTime.tryParse(row['created_at'] as String? ?? ''),
            productDeleted: row['product_deleted'] as bool? ?? false,
            deletedProductName: row['deleted_product_name'] as String?,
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
    final firstMessages = <String, Map<String, dynamic>>{};
    final latestMessageTimes = <String, DateTime>{};
    final latestIncomingTimes = <String, DateTime>{};
    final adminMessageConversations = <String>{};

    const pageSize = 500;
    for (var offset = 0; ; offset += pageSize) {
      final messages = await _supabase
          .from('messages')
          .select('conversation_id, sender_id, created_at')
          .inFilter('conversation_id', conversationIds)
          .order('created_at', ascending: true)
          .order('id', ascending: true)
          .range(offset, offset + pageSize - 1);
      for (final message in messages) {
        final conversationId = message['conversation_id'] as String;
        final senderId = message['sender_id'] as String;
        final createdAt = DateTime.parse(message['created_at'] as String);
        firstMessages.putIfAbsent(conversationId, () => message);
        latestMessageTimes[conversationId] = createdAt;
        if (senderId != userId) latestIncomingTimes[conversationId] = createdAt;
        if (senderId == adminUserId) {
          adminMessageConversations.add(conversationId);
        }
      }
      if (messages.length < pageSize) break;
    }

    final senderIds = firstMessages.values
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
      final firstMessage = firstMessages[conversation.id];
      final senderId = firstMessage?['sender_id'] as String?;
      return Conversation(
        id: conversation.id,
        productId: conversation.productId,
        userOne: conversation.userOne,
        userTwo: conversation.userTwo,
        createdAt: conversation.createdAt,
        latestMessageAt: latestMessageTimes[conversation.id],
        latestIncomingMessageAt: latestIncomingTimes[conversation.id],
        productName: conversation.productDeleted
            ? 'Product has been deleted'
            : conversation.productId == null
            ? 'Conversation'
            : productNames[conversation.productId] ??
                  'Product has been deleted',
        senderName: senderId == null
            ? 'No messages yet'
            : senderNames[senderId] ?? 'Unknown user',
        isAdminMessage: adminMessageConversations.contains(conversation.id),
        productDeleted:
            conversation.productDeleted ||
            (conversation.productId != null &&
                !productNames.containsKey(conversation.productId)),
        deletedProductName: conversation.deletedProductName,
      );
    }).toList()..sort(Conversation.compareByLatestMessage);
  }

  static Future<void> deleteConversation(String conversationId) async {
    final deletedRows = await _supabase
        .from('conversations')
        .delete()
        .eq('id', conversationId)
        .select('id');

    if (deletedRows.isEmpty) {
      throw StateError(
        'The conversation was not deleted. Check the conversations DELETE policy.',
      );
    }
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
