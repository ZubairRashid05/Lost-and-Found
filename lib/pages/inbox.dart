import 'package:flutter/material.dart';
import 'package:lost_and_found/model/conversation.dart';
import 'package:lost_and_found/pages/chat_page.dart';
import 'package:lost_and_found/services/conversation_read_state.dart';
import 'package:lost_and_found/services/conversation_service.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:lost_and_found/widgets/common_widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Class that shows chats and unread dots
class Inbox extends StatefulWidget {
  const Inbox({super.key});

  @override
  State<Inbox> createState() => _InboxState();
}

class _InboxState extends State<Inbox> with WidgetsBindingObserver {
  final _supabase = Supabase.instance.client;
  // List variable for the chats shown in the inbox
  List<Conversation> _conversations = [];
  // Set variable for chat Ids selected for deletion
  final Set<String> _selectedConversationIds = {};
  // RealtimeChannel variable for watching for chat updates
  RealtimeChannel? _conversationChannel;
  ConversationReadState? _readState;
  // Integer variable for the latest load number
  int _loadVersion = 0;
  // Boolean variable for whether chats are loading
  bool _isLoading = true;
  // Boolean variable for whether chat selection is on
  bool _isSelecting = false;

  // Function to load the inbox and start listening for updates
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ConversationReadState.changes.addListener(_updateUnreadIndicators);
    _loadConversations();
    _subscribeToConversations();
  }

  // Function to get the latest conversations for the signed-in user
  Future<void> _loadConversations() async {
    // Integer variable for this load's number, checked before using its results
    final loadVersion = ++_loadVersion;
    final user = UserService.currentUser;
    // Skip loading when the user is signed out
    if (user == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      // ConversationReadState variable for the saved read times
      final readState = _readState ?? await ConversationReadState.load();
      final conversations = await ConversationService.getForUser(
        userId: user.id,
        adminUserId: await UserService.getAdminUserId(),
      );

      // Ignore this load if the page closed or a newer load started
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
      // Hide the spinner only for the newest load on an open page
      if (mounted && loadVersion == _loadVersion) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Function to update the unread dots
  void _updateUnreadIndicators() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Refresh the inbox when the user returns to the app
    if (state == AppLifecycleState.resumed) _loadConversations();
  }

  // Function to start selecting chats for deletion
  void _startSelection() {
    setState(() => _isSelecting = true);
  }

  // Function to clear the checked chats and leave selection mode
  void _cancelSelection() {
    setState(() {
      _isSelecting = false;
      _selectedConversationIds.clear();
    });
  }

  // Function to select all chats or clear the selection
  void _toggleSelectAll() {
    setState(() {
      // If every conversation is already checked, clear the whole selection
      if (_selectedConversationIds.length == _conversations.length) {
        _selectedConversationIds.clear();
      } else {
        // Otherwise add every conversation ID to the selection
        _selectedConversationIds
          ..clear()
          ..addAll(_conversations.map((conversation) => conversation.id));
      }
    });
  }

  // Function to confirm the selection before deleting the chosen chats
  Future<void> _deleteSelectedConversations() async {
    // Skip confirmation if no chats are selected
    if (_selectedConversationIds.isEmpty) return;

    final confirmed = await showAppConfirmationDialog(
      context: context,
      title: 'Delete conversations?',
      message:
          'Remove ${_selectedConversationIds.length} conversation${_selectedConversationIds.length == 1 ? '' : 's'} from your inbox?',
      confirmLabel: 'Delete',
      confirmColor: Colors.red,
    );

    // Leave the chats alone if the user cancels
    if (!confirmed) return;

    try {
      // Set variable for a copy of the selected chat Ids
      final selectedIds = _selectedConversationIds.toSet();
      await Future.wait(
        selectedIds.map(ConversationService.deleteConversation),
      );
      // Skip the update if the page closed during deletion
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

  // Function to refresh the inbox when its data changes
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
            // Dynamic variable for the changed user's Id
            final id = payload.newRecord['id'];
            // Reload if the changed user is in a chat
            if (_conversations.any((c) => c.userOne == id || c.userTwo == id)) {
              _loadConversations();
            }
          },
        )
        // Reload when the listener is ready
        .subscribe((status, _) {
          if (status == RealtimeSubscribeStatus.subscribed) {
            _loadConversations();
          }
        });
  }

  // Function to stop listening when the inbox closes
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ConversationReadState.changes.removeListener(_updateUnreadIndicators);
    // Remove the live connection if the inbox opened one
    if (_conversationChannel != null) {
      _supabase.removeChannel(_conversationChannel!);
    }
    super.dispose();
  }

  // Function to show the inbox or selection controls
  @override
  Widget build(BuildContext context) {
    final user = UserService.currentUser;

    // Show the sign-in prompt if there is no current user
    if (user == null) {
      // Scaffold widget for the signed-out inbox
      return Scaffold(
        appBar: AppBar(title: const Text('Inbox')),
        // Center the sign-in message in the empty inbox
        body: const Center(child: Text('Sign in to view your messages.')),
      );
    }

    // Scaffold widget for the inbox list and its top bar
    return Scaffold(
      // AppBar widget for the inbox title and selection buttons
      appBar: AppBar(
        title: Text(_isSelecting ? 'Select' : 'Inbox'),
        // Show selection buttons or the delete button
        actions: _isSelecting
            ? [
                TextButton.icon(
                  // Let one button select all chats or clear the selection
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
                  // Enable Delete only when a chat is selected
                  onPressed: _selectedConversationIds.isEmpty
                      ? null
                      : _deleteSelectedConversations,
                  tooltip: 'Delete selected',
                  icon: const Icon(Icons.delete_outline),
                ),
                IconButton(
                  // Exit selection mode and clear the selection
                  onPressed: _cancelSelection,
                  tooltip: 'Cancel',
                  icon: const Icon(Icons.close),
                ),
              ]
            : [
                IconButton(
                  // Only offer selection mode when the inbox has chats
                  onPressed: _conversations.isEmpty ? null : _startSelection,
                  tooltip: 'Delete conversations',
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
      ),
      // Use a spinner while the chat list loads
      body: _isLoading
          ? const AppLoadingState()
          : RefreshIndicator(
              // Pull down to reload the chat list
              onRefresh: _loadConversations,
              child: _conversations.isEmpty
                  ? ListView(
                      // Keep the empty list scrollable so pull-to-refresh works
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 180),
                        Center(child: Text('No conversations yet.')),
                      ],
                    )
                  : ListView.separated(
                      // Space between the chat cards and the screen edges
                      padding: const EdgeInsets.all(16),
                      itemCount: _conversations.length,
                      // Leave a gap between chat cards
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        // Conversation variable for the chat for this row
                        final conversation = _conversations[index];
                        final otherUserId = conversation.otherUserId(user.id);
                        // Boolean variable for whether the chat has an admin message
                        final isAdminMessage = conversation.isAdminMessage;
                        // Boolean variable for whether a reply came in since the chat was read
                        final hasUnread =
                            _readState?.hasUnread(
                              user.id,
                              conversation.id,
                              conversation.latestIncomingMessageAt,
                            ) ??
                            false;
                        // Boolean variable for whether this chat is selected
                        final isSelected = _selectedConversationIds.contains(
                          conversation.id,
                        );

                        // Card widget for one chat with a border for admin messages
                        return Card(
                          shape: isAdminMessage
                              ? RoundedRectangleBorder(
                                  // Round the corners of a chat card with an admin message
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(
                                    color: Colors.amber.shade700,
                                    width: 1.2,
                                  ),
                                )
                              : null,
                          // ListTile widget for the icon, chat title, and sender
                          child: ListTile(
                            enabled:
                                !_isSelecting && !conversation.productDeleted,
                            leading: _isSelecting
                                ? Checkbox(
                                    value: isSelected,
                                    // Add or remove the chat when its checkbox changes
                                    onChanged: (selected) {
                                      setState(() {
                                        // Add this conversation to the selection when the checkbox
                                        // is checked
                                        if (selected == true) {
                                          _selectedConversationIds.add(
                                            conversation.id,
                                          );
                                        } else {
                                          // Remove the ID when the checkbox is cleared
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
                                      // Show a dot if the chat has an unread reply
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
                            // Select the chat or open it if its post still exists
                            onTap: _isSelecting
                                ? () {
                                    setState(() {
                                      // Tapping an already selected conversation removes it from
                                      // the selection
                                      if (isSelected) {
                                        _selectedConversationIds.remove(
                                          conversation.id,
                                        );
                                      } else {
                                        // Tapping an unselected conversation adds it to the
                                        // selection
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
                                    // Refresh the inbox after leaving the chat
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
