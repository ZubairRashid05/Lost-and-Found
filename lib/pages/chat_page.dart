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

// Class that shows the messages exchanged with another user
class ChatPage extends StatefulWidget {
  // String variable for the chat Id
  final String? conversationId;
  // String variable for the other user's Id
  final String otherUserId;
  // String variable for the post Id
  final String? productId;

  // ChatPage constructor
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
  // TextEditingController variable for what the user types
  final _messageController = TextEditingController();
  // ScrollController variable for scrolling through messages
  final _scrollController = ScrollController();
  // String variable for the current chat Id
  String? _conversationId;
  // Stream variable for live chat messages
  Stream<List<Message>>? _messagesStream;
  // Future variable for looking up the admin Id
  late final Future<String?> _adminUserIdFuture;
  // DateTime variable for the newest reply marked as read
  DateTime? _latestMarkedRead;
  // RealtimeChannel variable for watching the other user's profile
  RealtimeChannel? _profileChannel;
  // Boolean variable for whether a message is being sent
  bool _isSending = false;
  // UserProfile variable for the other user
  UserProfile? _otherUser;

  // Function to load the chat and the other user's profile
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
    // Reload the name when the profile changes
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
    // Check for unread messages when the app reopens
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }

  // Function to mark replies as read
  Future<void> _markVisibleMessagesRead(
    String conversationId,
    String userId,
    DateTime latestIncoming,
  ) async {
    try {
      final readState = await ConversationReadState.load();
      // AppLifecycleState variable for whether the app is in the foreground
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      // Skip if the chat is hidden, the user or chat changed, or the reply was already read
      if (!mounted ||
          ModalRoute.of(context)?.isCurrent != true ||
          (lifecycle != null && lifecycle != AppLifecycleState.resumed) ||
          UserService.currentUser?.id != userId ||
          _conversationId != conversationId ||
          _latestMarkedRead?.isBefore(latestIncoming) == false) {
        return;
      }
      // Save the latest read time on the device
      _latestMarkedRead = latestIncoming;
      await readState.markRead(userId, conversationId, latestIncoming);
    } catch (error) {
      debugPrint('Error saving read status: $error');
    }
  }

  // Function to scroll to the latest message
  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Scroll only once the controller is connected to the list
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // Function to get the display name for the chat header
  Future<void> _loadOtherUser() async {
    debugPrint('Loading chat user: ${widget.otherUserId}');
    final user = await UserService.getUser(widget.otherUserId);
    // Stop if the chat closed while the profile was loading
    if (!mounted) return;

    setState(() {
      _otherUser = user;
    });
  }

  // Function to upload a chat photo and get its link
  Future<String> _uploadChatImage(File image, String conversationId) async {
    final user = UserService.currentUser;
    // Sign in before uploading a photo
    if (user == null) {
      throw StateError('You must be signed in to send images.');
    }

    // String variable for the photo's file extension
    final extension = image.path.split('.').last.toLowerCase();
    final fileName = '${DateTime.now().microsecondsSinceEpoch}.$extension';
    // String variable for where the chat photo is saved
    final path = 'chat/$conversationId/${user.id}/$fileName';

    // Reuse the app's existing public image bucket
    await _supabase.storage.from('post_images').upload(path, image);
    return _supabase.storage.from('post_images').getPublicUrl(path);
  }

  // Function to open or start a chat
  Future<String> _getOrCreateConversation(String currentUserId) async {
    // Reuse the chat Id if it already exists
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

  // Function to send the typed message to the conversation
  Future<void> _sendMessage({String? imageUrl}) async {
    // String variable for the reply with spaces trimmed
    final text = _messageController.text.trim();
    // UserProfile variable for the user sending the message
    final user = UserService.currentUser;
    // Skip if the message is empty, the user is signed out, or a send is running
    if ((text.isEmpty && imageUrl == null) || user == null || _isSending) {
      return;
    }

    // Set sending state to true to prevent duplicate concurrent submissions
    setState(() => _isSending = true);

    try {
      // Get or create conversation identifier
      final conversationId = await _getOrCreateConversation(user.id);

      // Send the message through the conversation service
      await ConversationService.sendMessage(
        conversationId: conversationId,
        senderId: user.id,
        body: text,
        imageUrl: imageUrl,
      );

      // Clear text input and scroll to bottom
      _messageController.clear();
      _scrollToBottom();
      // Refresh the chat UI after sending
      if (mounted) setState(() {});
    } catch (error) {
      // Display snackbar notification if sending fails
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            UserService.isConnectionError(error)
                ? UserService.connectionErrorMessage
                : 'Could not send message. Please try again.',
          ),
        ),
      );
    } finally {
      // Reset sending state back to false
      if (mounted) setState(() => _isSending = false);
    }
  }

  // Function to pick and send a photo
  Future<void> _pickAndSendImage() async {
    // Skip the image picker while another send is in progress
    if (_isSending) return;

    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1600,
    );
    // Stop if no photo was picked or the chat closed
    if (image == null || !mounted) return;

    setState(() => _isSending = true);

    try {
      final user = UserService.currentUser;
      // Check that the user is still signed in
      if (user == null) {
        throw StateError('You must be signed in to send images.');
      }

      final conversationId = await _getOrCreateConversation(user.id);
      // String variable for the uploaded photo link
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            UserService.isConnectionError(error)
                ? UserService.connectionErrorMessage
                : 'Could not send image. Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  // Function to clean up when the chat closes
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final profileChannel = _profileChannel;
    // Remove the listener only if this chat opened one
    if (profileChannel != null) _supabase.removeChannel(profileChannel);
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // Function to show messages and reply controls
  @override
  Widget build(BuildContext context) {
    final currentUserId = UserService.currentUser?.id;
    // Boolean variable for whether this chat is on screen
    final isCurrentRoute = ModalRoute.isCurrentOf(context) == true;
    // Scaffold widget for the chat screen
    return Scaffold(
      // AppBar widget for the other user's name
      appBar: AppBar(title: Text(_otherUser?.username ?? 'Loading...')),
      // Column widget for the message list above the reply row
      body: Column(
        children: [
          // Expanded widget to give the chat list the space above the reply row
          Expanded(
            child: _messagesStream == null
                ? const Center(child: Text('Start the conversation.'))
                : FutureBuilder<String?>(
                    future: _adminUserIdFuture,
                    builder: (context, adminSnapshot) {
                      // Wait for the admin Id
                      if (adminSnapshot.connectionState !=
                          ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      // String variable for the admin Id
                      final adminUserId = adminSnapshot.data;
                      return StreamBuilder<List<Message>>(
                        stream: _messagesStream,
                        initialData: ChatService.cachedMessages(
                          _conversationId!,
                        ),
                        builder: (context, snapshot) {
                          // Show an error if messages fail to load
                          if (snapshot.hasError) {
                            return const AppErrorState(
                              message: 'Could not load messages.',
                            );
                          }
                          // Show a spinner until the first list of messages arrives
                          if (!snapshot.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }

                          // List variable for messages sorted newest first
                          final messages = [
                            ...snapshot.data!,
                          ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

                          // Show a prompt if there are no messages yet
                          if (messages.isEmpty) {
                            return const Center(
                              child: Text('Start the conversation.'),
                            );
                          }

                          // Find the latest reply to mark as read
                          if (isCurrentRoute && currentUserId != null) {
                            for (final message in messages) {
                              // Skip messages from the signed-in user
                              if (message.senderId == currentUserId) continue;
                              // DateTime variable for the newest reply time
                              final latestIncoming = message.createdAt;
                              // Only mark a reply newer than the last one read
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

                          // ListView widget for scrolling through messages
                          return ListView.builder(
                            // Use the chat scroll controller to jump to the latest message
                            controller: _scrollController,
                            reverse:
                                true, // Opens at bottom with most recent chats
                            // Space around the message list
                            padding: const EdgeInsets.all(16),
                            itemCount: messages.length,
                            itemBuilder: (context, index) {
                              // Message variable for the message for this row
                              final message = messages[index];
                              // String variable for the message sender's Id
                              final senderId = message.senderId;
                              // Boolean variable for whether the signed-in user sent the message
                              final isMine = senderId == currentUserId;
                              // Boolean variable for whether the admin sent the message
                              final isAdminMessage = senderId == adminUserId;

                              // Align widget for message bubble alignment
                              return Align(
                                alignment: isMine
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                // Container widget for message bubble styling
                                child: Container(
                                  // Limit how wide a message bubble can get
                                  constraints: BoxConstraints(
                                    maxWidth:
                                        MediaQuery.sizeOf(context).width * 0.78,
                                  ),
                                  // Space between message bubbles
                                  margin: const EdgeInsets.only(bottom: 10),
                                  // Space inside each message bubble
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  // Pick the bubble colour and round its corners
                                  decoration: BoxDecoration(
                                    color: isAdminMessage
                                        ? Colors.amber.shade100
                                        : isMine
                                        ? Theme.of(context).colorScheme.primary
                                        : Theme.of(context)
                                              .colorScheme
                                              .surfaceContainer,
                                    // Round the message bubble corners
                                    borderRadius: BorderRadius.circular(16),
                                    border: isAdminMessage
                                        ? Border.all(
                                            color: Colors.amber.shade700,
                                            width: 1.5,
                                          )
                                        : null,
                                  ),
                                  // Column widget for message content stack
                                  child: Column(
                                    // Line up the admin label and the message on the left
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      // Add the admin label above the message only for admin
                                      // replies
                                      if (isAdminMessage)
                                        // Row widget for admin header label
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
                                      // TextMessage widget for message body and image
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
          // SafeArea widget for text input row at bottom
          SafeArea(
            // Padding widget to keep the reply row away from the edges
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              // Row widget for send controls
              child: Row(
                children: [
                  // IconButton widget for image picker
                  IconButton(
                    // Disable photo picking while a message is sending
                    onPressed: _isSending ? null : _pickAndSendImage,
                    tooltip: 'Send image',
                    icon: const Icon(Icons.image_outlined),
                  ),
                  // Small gap between the photo button and the text field
                  const SizedBox(width: 4),
                  // Expanded widget for message text field
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      textInputAction: TextInputAction.send,
                      // Send the message when the keyboard Send key is pressed
                      onSubmitted: (_) => _sendMessage(),
                      // Show a hint and an outline around the message field
                      decoration: const InputDecoration(
                        hintText: 'Message',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  // Space between the text field and the send button
                  const SizedBox(width: 8),
                  // IconButton widget for send button
                  IconButton.filled(
                    // Disable the send button until the current reply finishes
                    onPressed: _isSending ? null : _sendMessage,
                    // Show a spinner in place of the send arrow
                    icon: _isSending
                        // SizedBox widget to keep the spinner the size of the send icon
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
