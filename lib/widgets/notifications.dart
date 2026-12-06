import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:lost_and_found/main.dart';
import 'package:lost_and_found/pages/chat_page.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// FlutterLocalNotificationsPlugin variable for showing local notifications
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

/// Function to set up notifications and handle taps
Future<void> initNotifications() async {
  const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
  const iosSettings = DarwinInitializationSettings(
    requestAlertPermission: true,
    requestBadgePermission: true,
    requestSoundPermission: true,
  );

  const settings = InitializationSettings(
    android: androidSettings,
    iOS: iosSettings,
  );

  await flutterLocalNotificationsPlugin.initialize(
    settings,
    onDidReceiveNotificationResponse: (NotificationResponse response) {
      debugPrint('Notification clicked with payload: ${response.payload}');
      // Read the chat Ids only when the alert has them
      if (response.payload != null && response.payload!.isNotEmpty) {
        // List variable for the chat and sender Ids from the tap
        final parts = response.payload!.split('|');
        // String variable for the chat Id from the notification
        final conversationId = parts[0];
        final senderId = parts.length > 1 ? parts[1] : '';

        // Open the chat when the notification includes a sender ID
        if (senderId.isNotEmpty) {
          navigatorKey.currentState?.push(
            MaterialPageRoute(
              builder: (_) => ChatPage(
                conversationId:
                    conversationId.isNotEmpty ? conversationId : null,
                otherUserId: senderId,
              ),
            ),
          );
        }
      }
    },
  );

  // AndroidFlutterLocalNotificationsPlugin variable for the Android notification controls
  final androidImplementation = flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  // AndroidNotificationChannel variable for the high-priority Android channel
  // Android
  const AndroidNotificationChannel channel = AndroidNotificationChannel(
    'chat_messages_channel',
    'Chat Messages',
    description: 'System notifications for incoming chat messages',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  await androidImplementation?.createNotificationChannel(channel);
  await androidImplementation?.requestNotificationsPermission();
}

/// Function to show a chat notification
Future<void> showChatNotification({
  required int notificationId,
  required String senderName,
  required String messageBody,
  String? conversationId,
  String? senderId,
}) async {
  const androidDetails = AndroidNotificationDetails(
    'chat_messages_channel',
    'Chat Messages',
    channelDescription: 'System notifications for incoming chat messages',
    importance: Importance.max,
    priority: Priority.high,
    showWhen: true,
    enableVibration: true,
    playSound: true,
    icon: '@mipmap/ic_launcher',
  );

  const iosDetails = DarwinNotificationDetails(
    presentAlert: true,
    presentBadge: true,
    presentSound: true,
  );

  const details = NotificationDetails(
    android: androidDetails,
    iOS: iosDetails,
  );

  // String variable for the message text or photo label
  final textDisplay =
      messageBody.isNotEmpty ? messageBody : 'Sent a photo attachment 📷';

  // String variable for the Ids needed to open the chat
  final payload = '${conversationId ?? ''}|${senderId ?? ''}';

  await flutterLocalNotificationsPlugin.show(
    notificationId,
    'Message from $senderName',
    textDisplay,
    details,
    payload: payload,
  );
}

/// Class that watches for new chat messages
class ChatNotificationService {
  static final _supabase = Supabase.instance.client;
  // RealtimeChannel variable for watching for new messages
  static RealtimeChannel? _messageChannel;

  /// Function to start watching Supabase for incoming messages
  static Future<void> listenForIncomingMessages() async {
    final currentUser = UserService.currentUser;
    // Skip the notification listener when there is no signed-in recipient
    if (currentUser == null) return;

    // Remove existing channel subscription if any
    stopListening();

    _messageChannel = _supabase
        .channel('public:messages_notifications')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          callback: (payload) async {
            // Map variable for the new message from Supabase
            final newRecord = payload.newRecord;
            final senderId = newRecord['sender_id'] as String?;
            final conversationId = newRecord['conversation_id'] as String?;

            // Skip messages with no sender or sent by this user
            if (senderId == null || senderId == currentUser.id) {
              return;
            }

            // Check whether the user is in the chat
            if (conversationId != null) {
              // Map variable for the people in the chat
              final conversationData = await _supabase
                  .from('conversations')
                  .select('user_one, user_two')
                  .eq('id', conversationId)
                  .maybeSingle();

              // Check the participant IDs when Supabase returns the conversation row
              if (conversationData != null) {
                final userOne = conversationData['user_one'] as String?;
                final userTwo = conversationData['user_two'] as String?;

                // Skip the alert if the user is outside the chat
                if (currentUser.id != userOne && currentUser.id != userTwo) {
                  return;
                }
              }
            }

            // String variable for the message text or an empty string
            final body = newRecord['body'] as String? ?? '';

            // Map variable for the sender's profile row
            final senderData = await _supabase
                .from('users')
                .select('username')
                .eq('id', senderId)
                .maybeSingle();

            // String variable for the sender's name or a fallback label
            final senderName =
                senderData?['username'] as String? ?? 'Campus Member';

            // Trigger system local notification ONLY for the RECEIVER
            await showChatNotification(
              notificationId:
                  DateTime.now().millisecondsSinceEpoch ~/ 1000,
              senderName: senderName,
              messageBody: body,
              conversationId: conversationId,
              senderId: senderId,
            );
          },
        )
        .subscribe();
  }

  /// Function to remove the live subscription for message notifications
  static void stopListening() {
    // Remove the listener only if one was started
    if (_messageChannel != null) {
      _supabase.removeChannel(_messageChannel!);
      _messageChannel = null;
    }
  }
}

/// Class that shows the notification settings and test button
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  // Boolean variable for whether notifications are on
  bool _notificationsEnabled = true;

  @override
  void initState() {
    super.initState();
    initNotifications();
    ChatNotificationService.listenForIncomingMessages();
  }

  // Function to send a test notification
  void _triggerTestNotification() async {
    const testSenderId = 'test_sender_123';
    const testConversationId = 'test_conv_123';

    // Simulate an incoming notification from another campus member (Receiver side)
    await showChatNotification(
      notificationId: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      senderName: 'Alex',
      messageBody: 'Hey! I think I found your lost keys near SIRC.',
      conversationId: testConversationId,
      senderId: testSenderId,
    );

    // Show the test result if settings is open
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Test incoming message notification received! Check your notification bar.'),
      ),
    );
  }

  // Function to show the notification switch and test button
  @override
  Widget build(BuildContext context) {
    // Scaffold widget for the notification settings screen
    return Scaffold(
      // AppBar widget for the Chat Notifications title
      appBar: AppBar(title: const Text('Chat Notifications')),
      body: Padding(
        // Space around the notification settings
        padding: const EdgeInsets.all(24),
        // Column widget to stack the heading, switch, and test button
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row widget to put the alert icon next to the heading
            const Row(
              children: [
                Icon(Icons.mark_chat_unread_outlined,
                    size: 32, color: Colors.deepPurple),
                SizedBox(width: 12),
                Text(
                  'Message Alerts',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            // Space below the Message Alerts heading
            const SizedBox(height: 16),
            const Text(
              'Receive instant system notifications in your device notification shade whenever another campus member sends you a message.',
              style: TextStyle(fontSize: 14),
            ),
            // Space before the notification switch
            const SizedBox(height: 24),
            SwitchListTile(
              title: const Text('Enable Chat Notifications'),
              subtitle: const Text('Get notified when receiving incoming messages'),
              value: _notificationsEnabled,
              // Update the switch and start or stop watching for messages
              onChanged: (bool value) {
                setState(() {
                  _notificationsEnabled = value;
                });
                // Watch for messages when the switch is on
                if (value) {
                  ChatNotificationService.listenForIncomingMessages();
                } else {
                  // Stop the message listener when the switch is turned off
                  ChatNotificationService.stopListening();
                }
              },
            ),
            // Divider widget to separate the switch from the test button
            const Divider(height: 32),
            ElevatedButton.icon(
              // Send a sample alert when the test button is tapped
              onPressed: _triggerTestNotification,
              icon: const Icon(Icons.notifications_active),
              label: const Text('Simulate Incoming Message Notification'),
              style: ElevatedButton.styleFrom(
                // Space inside the test notification button
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
