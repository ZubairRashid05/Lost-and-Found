import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lost_and_found/model/message.dart';
import 'package:lost_and_found/model/user.dart';
import 'package:lost_and_found/services/chat_service.dart';
import 'package:lost_and_found/services/conversation_read_state.dart';
import 'package:lost_and_found/services/conversation_service.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:lost_and_found/widgets/text_message.dart';
import 'package:lost_and_found/widgets/common_widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ChatPage extends StatefulWidget {
  final String? conversationId;
  final String otherUserId;
  final String? productId;

  const ChatPage({
    super.key,
    this.conversationId,
    required this.otherUserId,
    this.productId,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> with WidgetsBindingObserver {
  final _supabase = Supabase.instance.client;
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  String? _conversationId;
  Stream<List<Message>>? _messagesStream;
  late final Future<String?> _adminUserIdFuture;
  DateTime? _latestMarkedRead;
  RealtimeChannel? _profileChannel;
  bool _isSending = false;
  UserProfile? _otherUser;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _conversationId = widget.conversationId;
    _messagesStream = _conversationId == null
        ? null
        : ChatService.watch(_conversationId!);
    _adminUserIdFuture = UserService.getAdminUserId();
    _loadOtherUser();
    _profileChannel = _supabase
        .channel('chat-profile-${widget.otherUserId}-${identityHashCode(this)}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'users',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: widget.otherUserId,
          ),
          callback: (_) => _loadOtherUser(),
        )
        .subscribe();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }

  Future<void> _markVisibleMessagesRead(
    String conversationId,
    String userId,
    DateTime latestIncoming,
  ) async {
    try {
      final readState = await ConversationReadState.load();
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (!mounted ||
          ModalRoute.of(context)?.isCurrent != true ||
          (lifecycle != null && lifecycle != AppLifecycleState.resumed) ||
          UserService.currentUser?.id != userId ||
          _conversationId != conversationId ||
          _latestMarkedRead?.isBefore(latestIncoming) == false) {
        return;
      }
      _latestMarkedRead = latestIncoming;
      await readState.markRead(userId, conversationId, latestIncoming);
    } catch (error) {
      debugPrint('Error saving read status: $error');
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _loadOtherUser() async {
    debugPrint('Loading chat user: ${widget.otherUserId}');
    final user = await UserService.getUser(widget.otherUserId);
    if (!mounted) return;

    setState(() {
      _otherUser = user;
    });
  }

  Future<String> _uploadChatImage(File image, String conversationId) async {
    final user = UserService.currentUser;
    if (user == null) {
      throw StateError('You must be signed in to send images.');
    }

    final extension = image.path.split('.').last.toLowerCase();
    final fileName = '${DateTime.now().microsecondsSinceEpoch}.$extension';
    final path = 'chat/$conversationId/${user.id}/$fileName';

    // Reuse the app's existing public image bucket.
    await _supabase.storage.from('post_images').upload(path, image);
    return _supabase.storage.from('post_images').getPublicUrl(path);
  }

  Future<String> _getOrCreateConversation(String currentUserId) async {
    if (_conversationId != null) return _conversationId!;

    final conversationId = await ConversationService.getOrCreate(
      currentUserId: currentUserId,
      otherUserId: widget.otherUserId,
      productId: widget.productId,
    );
    _conversationId = conversationId;
    _messagesStream = ChatService.watch(conversationId);
    return conversationId;
  }

  Future<void> _sendMessage({String? imageUrl}) async {
    final text = _messageController.text.trim();
    final user = UserService.currentUser;
    if ((text.isEmpty && imageUrl == null) || user == null || _isSending) {
      return;
    }

    setState(() => _isSending = true);

    try {
      final conversationId = await _getOrCreateConversation(user.id);

      await ConversationService.sendMessage(
        conversationId: conversationId,
        senderId: user.id,
        body: text,
        imageUrl: imageUrl,
      );

      _messageController.clear();
      _scrollToBottom();
      if (mounted) setState(() {});
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not send message: $error')));
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _pickAndSendImage() async {
    if (_isSending) return;

    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (image == null || !mounted) return;

    setState(() => _isSending = true);

    try {
      final user = UserService.currentUser;
      if (user == null) {
        throw StateError('You must be signed in to send images.');
      }

      final conversationId = await _getOrCreateConversation(user.id);
      final imageUrl = await _uploadChatImage(File(image.path), conversationId);

      await ConversationService.sendMessage(
        conversationId: conversationId,
        senderId: user.id,
        body: '',
        imageUrl: imageUrl,
      );

      _scrollToBottom();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not send image: $error')));
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final profileChannel = _profileChannel;
    if (profileChannel != null) _supabase.removeChannel(profileChannel);
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = UserService.currentUser?.id;
    final isCurrentRoute = ModalRoute.isCurrentOf(context) == true;
    return Scaffold(
      appBar: AppBar(title: Text(_otherUser?.username ?? 'Loading...')),
      body: Column(
        children: [
          Expanded(
            child: _messagesStream == null
                ? const Center(child: Text('Start the conversation.'))
                : FutureBuilder<String?>(
                    future: _adminUserIdFuture,
                    builder: (context, adminSnapshot) {
                      if (adminSnapshot.connectionState !=
                          ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      final adminUserId = adminSnapshot.data;
                      return StreamBuilder<List<Message>>(
                        stream: _messagesStream,
                        initialData: ChatService.cachedMessages(
                          _conversationId!,
                        ),
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return const AppErrorState(
                              message: 'Could not load messages.',
                            );
                          }
                          if (!snapshot.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }

                          // Sort newest first so reverse ListView anchors to the bottom
                          final messages = [
                            ...snapshot.data!,
                          ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

                          if (messages.isEmpty) {
                            return const Center(
                              child: Text('Start the conversation.'),
                            );
                          }

                          if (isCurrentRoute && currentUserId != null) {
                            for (final message in messages) {
                              if (message.senderId == currentUserId) continue;
                              final latestIncoming = message.createdAt;
                              if (_latestMarkedRead?.isBefore(latestIncoming) !=
                                  false) {
                                WidgetsBinding.instance.addPostFrameCallback((
                                  _,
                                ) {
                                  _markVisibleMessagesRead(
                                    message.conversationId,
                                    currentUserId,
                                    latestIncoming,
                                  );
                                });
                              }
                              break;
                            }
                          }

                          return ListView.builder(
                            controller: _scrollController,
                            reverse:
                                true, // Opens at bottom with most recent chats
                            padding: const EdgeInsets.all(16),
                            itemCount: messages.length,
                            itemBuilder: (context, index) {
                              final message = messages[index];
                              final senderId = message.senderId;
                              final isMine = senderId == currentUserId;
                              final isAdminMessage = senderId == adminUserId;

                              return Align(
                                alignment: isMine
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: Container(
                                  constraints: BoxConstraints(
                                    maxWidth:
                                        MediaQuery.sizeOf(context).width * 0.78,
                                  ),
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isAdminMessage
                                        ? Colors.amber.shade100
                                        : isMine
                                        ? Theme.of(context).colorScheme.primary
                                        : Theme.of(context)
                                              .colorScheme
                                              .surfaceContainer,
                                    borderRadius: BorderRadius.circular(16),
                                    border: isAdminMessage
                                        ? Border.all(
                                            color: Colors.amber.shade700,
                                            width: 1.5,
                                          )
                                        : null,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (isAdminMessage)
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.admin_panel_settings,
                                              size: 16,
                                              color: Colors.amber.shade900,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              'ADMIN MESSAGE',
                                              style: TextStyle(
                                                color: Colors.amber.shade900,
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      if (isAdminMessage)
                                        const SizedBox(height: 6),
                                      TextMessage(
                                        body: message.body,
                                        imageUrl: message.imageUrl,
                                        isMine: isMine && !isAdminMessage,
                                        isAdmin: isAdminMessage,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _isSending ? null : _pickAndSendImage,
                    tooltip: 'Send image',
                    icon: const Icon(Icons.image_outlined),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: const InputDecoration(
                        hintText: 'Message',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _isSending ? null : _sendMessage,
                    icon: _isSending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
