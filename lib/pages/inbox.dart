import 'package:flutter/material.dart';
import 'package:lost_and_found/model/conversation.dart';
import 'package:lost_and_found/pages/chat_page.dart';
import 'package:lost_and_found/services/conversation_read_state.dart';
import 'package:lost_and_found/services/conversation_service.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:lost_and_found/widgets/common_widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class Inbox extends StatefulWidget {
  const Inbox({super.key});

  @override
  State<Inbox> createState() => _InboxState();
}

class _InboxState extends State<Inbox> with WidgetsBindingObserver {
  final _supabase = Supabase.instance.client;
  List<Conversation> _conversations = [];
  final Set<String> _selectedConversationIds = {};
  RealtimeChannel? _conversationChannel;
  ConversationReadState? _readState;
  int _loadVersion = 0;
  bool _isLoading = true;
  bool _isSelecting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ConversationReadState.changes.addListener(_updateUnreadIndicators);
    _loadConversations();
    _subscribeToConversations();
  }

  Future<void> _loadConversations() async {
    final loadVersion = ++_loadVersion;
    final user = UserService.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final readState = _readState ?? await ConversationReadState.load();
      final conversations = await ConversationService.getForUser(
        userId: user.id,
        adminUserId: await UserService.getAdminUserId(),
      );

      if (!mounted || loadVersion != _loadVersion) return;
      setState(() {
        _readState = readState;
        _conversations = conversations;
        _selectedConversationIds.removeWhere(
          (id) => !conversations.any((conversation) => conversation.id == id),
        );
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Error loading conversations: $error');
      if (mounted && loadVersion == _loadVersion) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _updateUnreadIndicators() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadConversations();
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
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          callback: (_) => _loadConversations(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'users',
          callback: (payload) {
            final id = payload.newRecord['id'];
            if (_conversations.any((c) => c.userOne == id || c.userTwo == id)) {
              _loadConversations();
            }
          },
        )
        .subscribe((status, _) {
          if (status == RealtimeSubscribeStatus.subscribed) {
            _loadConversations();
          }
        });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ConversationReadState.changes.removeListener(_updateUnreadIndicators);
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
        title: Text(_isSelecting ? 'Select' : 'Inbox'),
        actions: _isSelecting
            ? [
                TextButton.icon(
                  onPressed: _toggleSelectAll,
                  icon: Icon(
                    _selectedConversationIds.length == _conversations.length
                        ? Icons.deselect
                        : Icons.select_all,
                  ),
                  label: Text(
                    _selectedConversationIds.length == _conversations.length
                        ? 'Deselect all'
                        : 'Select all',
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
                        final hasUnread =
                            _readState?.hasUnread(
                              user.id,
                              conversation.id,
                              conversation.latestIncomingMessageAt,
                            ) ??
                            false;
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
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (hasUnread) ...[
                                        Tooltip(
                                          message: 'Unread messages',
                                          child: Icon(
                                            Icons.circle,
                                            size: 10,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                      ],
                                      Icon(
                                        conversation.productDeleted
                                            ? Icons.lock_outline
                                            : Icons.chevron_right,
                                      ),
                                    ],
                                  ),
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
                                : () async {
                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ChatPage(
                                          conversationId: conversation.id,
                                          otherUserId: otherUserId,
                                          productId: conversation.productId,
                                        ),
                                      ),
                                    );
                                    if (mounted) _loadConversations();
                                  },
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
