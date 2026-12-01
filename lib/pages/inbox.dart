import 'package:flutter/material.dart';
import 'package:lost_and_found/pages/chat_page.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class Inbox extends StatefulWidget {
  const Inbox({super.key});

  @override
  State<Inbox> createState() => _InboxState();
}

class _InboxState extends State<Inbox> {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _conversations = [];
  RealtimeChannel? _conversationChannel;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadConversations();
    _subscribeToConversations();
  }

  Future<void> _loadConversations() async {
    final user = UserService.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final adminUserId = await UserService.getAdminUserId();
      final rows = await _supabase
          .from('conversations')
          .select('id, product_id, user_one, user_two, created_at, updated_at')
          .or('user_one.eq.${user.id},user_two.eq.${user.id}')
          .order('updated_at', ascending: false);

      final conversations = List<Map<String, dynamic>>.from(rows);
      final conversationIds = conversations
          .map((conversation) => conversation['id'] as String)
          .toList();
      final productIds = conversations
          .map((conversation) => conversation['product_id'] as String?)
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

      final latestMessages = <String, Map<String, dynamic>>{};
      if (conversationIds.isNotEmpty) {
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

      for (final conversation in conversations) {
        final conversationId = conversation['id'] as String;
        final productId = conversation['product_id'] as String?;
        final latestMessage = latestMessages[conversationId];
        final senderId = latestMessage?['sender_id'] as String?;
        conversation['product_name'] = productId == null
            ? 'Conversation'
            : productNames[productId] ?? 'Deleted product';
        conversation['sender_name'] = senderId == null
            ? 'No messages yet'
            : senderNames[senderId] ?? 'Unknown user';
        conversation['is_admin_message'] =
            senderId != null && senderId == adminUserId;
      }

      if (!mounted) return;
      setState(() {
        _conversations = conversations;
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Error loading conversations: $error');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _subscribeToConversations() {
    _conversationChannel = _supabase
        .channel('inbox-conversations')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'conversations',
          callback: (_) => _loadConversations(),
        )
        .subscribe();
  }

  @override
  void dispose() {
    if (_conversationChannel != null) {
      _supabase.removeChannel(_conversationChannel!);
    }
    super.dispose();
  }

  String _otherUserId(Map<String, dynamic> conversation, String userId) {
    return conversation['user_one'] == userId
        ? conversation['user_two'] as String
        : conversation['user_one'] as String;
  }

  @override
  Widget build(BuildContext context) {
    final user = UserService.currentUser;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Inbox')),
        body: const Center(child: Text('Sign in to view your messages.')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Inbox')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadConversations,
              child: _conversations.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 180),
                        Center(child: Text('No conversations yet.')),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _conversations.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final conversation = _conversations[index];
                        final otherUserId = _otherUserId(conversation, user.id);
                        final isAdminMessage =
                            conversation['is_admin_message'] == true;

                        return Card(
                          shape: isAdminMessage
                              ? RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(
                                    color: Colors.amber.shade700,
                                    width: 1.2,
                                  ),
                                )
                              : null,
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: isAdminMessage
                                  ? Colors.amber.shade100
                                  : null,
                              child: Icon(
                                isAdminMessage
                                    ? Icons.admin_panel_settings
                                    : Icons.person,
                                color: isAdminMessage
                                    ? Colors.amber.shade900
                                    : null,
                              ),
                            ),
                            title: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  conversation['product_name'] as String? ??
                                      'Conversation',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Text(
                              'Sent by ${conversation['sender_name'] as String? ?? 'Unknown user'}',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ChatPage(
                                    conversationId:
                                        conversation['id'] as String,
                                    otherUserId: otherUserId,
                                    productId:
                                        conversation['product_id'] as String?,
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
