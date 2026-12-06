import 'package:lost_and_found/model/conversation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Class that reads and writes chats and messages in Supabase
class ConversationService {
  static final _supabase = Supabase.instance.client;

  // Function to find or create a chat for the post
  static Future<String> getOrCreate({
    required String currentUserId,
    required String otherUserId,
    String? productId,
  }) async {
    // List variable for the two user Ids in order
    final participantIds = [currentUserId, otherUserId]..sort();

    // Look for a matching chat if there is a post
    if (productId != null) {
      final existing = await _supabase
          .from('conversations')
          .select('id')
          .eq('product_id', productId)
          .eq('user_one', participantIds[0])
          .eq('user_two', participantIds[1])
          .maybeSingle();

      // String variable for the Id of a matching chat
      final existingId = existing?['id'] as String?;
      if (existingId != null) return existingId;
    }

    // Map variable for the new chat returned by Supabase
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

  // Function to load the inbox chats
  static Future<List<Conversation>> getForUser({
    required String userId,
    String? adminUserId,
  }) async {
    // List variable for chat rows for this user
    final rows = await _supabase
        .from('conversations')
        .select(
          'id, product_id, user_one, user_two, created_at, '
          'product_deleted, deleted_product_name',
        )
        .or('user_one.eq.$userId,user_two.eq.$userId');

    // List variable for the chats made from those rows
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

    // Skip the related queries when the user has no chats
    if (conversations.isEmpty) return conversations;

    // List variable for post Ids for looking up titles
    final productIds = conversations
        .map((conversation) => conversation.productId)
        .whereType<String>()
        .toSet()
        .toList();
    // Map variable for post titles by post Id
    final productNames = <String, String>{};
    // Look up post titles only if there are post Ids
    if (productIds.isNotEmpty) {
      final products = await _supabase
          .from('products')
          .select('id, name')
          .inFilter('id', productIds);
      // Save the title for each post
      for (final product in products) {
        productNames[product['id'] as String] =
            product['name'] as String? ?? 'Unnamed item';
      }
    }

    // List variable for chat Ids for loading messages
    final conversationIds = conversations
        .map((conversation) => conversation.id)
        .toList();
    // Map variable for the first message in each chat
    final firstMessages = <String, Map<String, dynamic>>{};
    final latestMessageTimes = <String, DateTime>{};
    // Map variable for the latest reply time for each chat
    final latestIncomingTimes = <String, DateTime>{};
    // Set variable for chats with an admin message
    final adminMessageConversations = <String>{};

    const pageSize = 500;
    // Read messages in batches, starting with the oldest
    for (var offset = 0; ; offset += pageSize) {
      final messages = await _supabase
          .from('messages')
          .select('conversation_id, sender_id, created_at')
          .inFilter('conversation_id', conversationIds)
          .order('created_at', ascending: true)
          .order('id', ascending: true)
          .range(offset, offset + pageSize - 1);
      // Read the chat Id, sender, and time for each message
      for (final message in messages) {
        final conversationId = message['conversation_id'] as String;
        final senderId = message['sender_id'] as String;
        final createdAt = DateTime.parse(message['created_at'] as String);
        // Keep the first message and update the latest time
        firstMessages.putIfAbsent(conversationId, () => message);
        latestMessageTimes[conversationId] = createdAt;
        // Update the reply time only for messages from someone else
        if (senderId != userId) latestIncomingTimes[conversationId] = createdAt;
        // Flag chats that contain a message from the admin
        if (senderId == adminUserId) {
          adminMessageConversations.add(conversationId);
        }
      }
      // Stop when a page has fewer rows than requested
      if (messages.length < pageSize) break;
    }

    // List variable for the first sender Ids
    final senderIds = firstMessages.values
        .map((message) => message['sender_id'] as String?)
        .whereType<String>()
        .toSet()
        .toList();
    // Map variable for sender names by user Id
    final senderNames = <String, String>{};
    // Skip the lookup if there are no senders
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

    // Add the post and message details, then sort the chats
    return conversations.map((conversation) {
      // Map variable for the chat's first message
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

  // Function to delete the chat and check it was removed
  static Future<void> deleteConversation(String conversationId) async {
    final deletedRows = await _supabase
        .from('conversations')
        .delete()
        .eq('id', conversationId)
        .select('id');

    // Report an error if the delete returned no matching row
    if (deletedRows.isEmpty) {
      throw StateError(
        'The conversation was not deleted. Check the conversations DELETE policy.',
      );
    }
  }

  // Function to add a message with an optional photo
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

    // Refresh the conversation update time after sending the message
    await _supabase
        .from('conversations')
        .update({'updated_at': DateTime.now().toIso8601String()})
        .eq('id', conversationId);
  }
}
