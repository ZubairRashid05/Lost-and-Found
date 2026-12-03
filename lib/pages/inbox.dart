import 'package:flutter/material.dart';
import 'package:lost_and_found/model/conversation.dart';
import 'package:lost_and_found/pages/chat_page.dart';
import 'package:lost_and_found/services/conversation_service.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:lost_and_found/widgets/common_widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class Inbox extends StatefulWidget {
  const Inbox({super.key});

  @override
  State<Inbox> createState() => _InboxState();
}

class _InboxState extends State<Inbox> {
  final _supabase = Supabase.instance.client;
  List<Conversation> _conversations = [];
  final Set<String> _selectedConversationIds = {};
  RealtimeChannel? _conversationChannel;
  bool _isLoading = true;
  bool _isSelecting = false;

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
      final conversations = await ConversationService.getForUser(
        userId: user.id,
        adminUserId: await UserService.getAdminUserId(),
      );

      if (!mounted) return;
      setState(() {
        _conversations = conversations;
        _selectedConversationIds.removeWhere(
          (id) => !conversations.any((conversation) => conversation.id == id),
        );
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Error loading conversations: $error');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _startSelection() {
    setState(() => _isSelecting = true);
  }

  void _cancelSelection() {
    setState(() {
      _isSelecting = false;
      _selectedConversationIds.clear();
    });
  }

  void _toggleSelectAll() {
    setState(() {
      if (_selectedConversationIds.length == _conversations.length) {
        _selectedConversationIds.clear();
      } else {
        _selectedConversationIds
          ..clear()
          ..addAll(_conversations.map((conversation) => conversation.id));
      }
    });
  }

  Future<void> _deleteSelectedConversations() async {
    if (_selectedConversationIds.isEmpty) return;

    final confirmed = await showAppConfirmationDialog(
      context: context,
      title: 'Delete conversations?',
      message:
          'Remove ${_selectedConversationIds.length} conversation${_selectedConversationIds.length == 1 ? '' : 's'} from your inbox?',
      confirmLabel: 'Delete',
      confirmColor: Colors.red,
    );

    if (!confirmed) return;

    try {
      final selectedIds = _selectedConversationIds.toSet();
      await Future.wait(
        selectedIds.map(ConversationService.deleteConversation),
      );
      if (!mounted) return;
      setState(() {
        _conversations.removeWhere((item) => selectedIds.contains(item.id));
        _selectedConversationIds.clear();
        _isSelecting = false;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete conversation: $error')),
      );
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
      appBar: AppBar(
        title: Text(_isSelecting ? 'Select conversations' : 'Inbox'),
        actions: _isSelecting
            ? [
                IconButton(
                  onPressed: _toggleSelectAll,
                  tooltip: 'Select all',
                  icon: Icon(
                    _selectedConversationIds.length == _conversations.length
                        ? Icons.deselect
                        : Icons.select_all,
                  ),
                ),
                IconButton(
                  onPressed: _selectedConversationIds.isEmpty
                      ? null
                      : _deleteSelectedConversations,
                  tooltip: 'Delete selected',
                  icon: const Icon(Icons.delete_outline),
                ),
                IconButton(
                  onPressed: _cancelSelection,
                  tooltip: 'Cancel',
                  icon: const Icon(Icons.close),
                ),
              ]
            : [
                IconButton(
                  onPressed: _conversations.isEmpty ? null : _startSelection,
                  tooltip: 'Delete conversations',
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
      ),
      body: _isLoading
          ? const AppLoadingState()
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
                        final otherUserId = conversation.otherUserId(user.id);
                        final isAdminMessage = conversation.isAdminMessage;
                        final isSelected = _selectedConversationIds.contains(
                          conversation.id,
                        );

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
                            enabled:
                                !_isSelecting && !conversation.productDeleted,
                            leading: _isSelecting
                                ? Checkbox(
                                    value: isSelected,
                                    onChanged: (selected) {
                                      setState(() {
                                        if (selected == true) {
                                          _selectedConversationIds.add(
                                            conversation.id,
                                          );
                                        } else {
                                          _selectedConversationIds.remove(
                                            conversation.id,
                                          );
                                        }
                                      });
                                    },
                                  )
                                : CircleAvatar(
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
                            title: Text(
                              conversation.productName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              'Sent by ${conversation.senderName}',
                            ),
                            trailing: _isSelecting
                                ? null
                                : conversation.productDeleted
                                ? const Icon(Icons.lock_outline)
                                : const Icon(Icons.chevron_right),
                            onTap: _isSelecting
                                ? () {
                                    setState(() {
                                      if (isSelected) {
                                        _selectedConversationIds.remove(
                                          conversation.id,
                                        );
                                      } else {
                                        _selectedConversationIds.add(
                                          conversation.id,
                                        );
                                      }
                                    });
                                  }
                                : conversation.productDeleted
                                ? null
                                : () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ChatPage(
                                          conversationId: conversation.id,
                                          otherUserId: otherUserId,
                                          productId: conversation.productId,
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
