import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:lost_and_found/main.dart';
import 'package:lost_and_found/pages/chat_page.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Global local notification plugin instance.
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

/// Initializes local notification settings for Android and iOS.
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
      if (response.payload != null && response.payload!.isNotEmpty) {
        final parts = response.payload!.split('|');
        final conversationId = parts[0];
        final senderId = parts.length > 1 ? parts[1] : '';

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

  final androidImplementation = flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  // Explicitly create High Importance Notification Channel on Android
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

/// Displays a system local push notification for an incoming chat message.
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

  final textDisplay =
      messageBody.isNotEmpty ? messageBody : 'Sent a photo attachment 📷';

  final payload = '${conversationId ?? ''}|${senderId ?? ''}';

  await flutterLocalNotificationsPlugin.show(
    notificationId,
    'Message from $senderName',
    textDisplay,
    details,
    payload: payload,
  );
}

/// Service managing Supabase Realtime listeners for incoming message system notifications.
class ChatNotificationService {
  static final _supabase = Supabase.instance.client;
  static RealtimeChannel? _messageChannel;

  /// Subscribes to new chat message inserts in Supabase database.
  static Future<void> listenForIncomingMessages() async {
    final currentUser = UserService.currentUser;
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
            final newRecord = payload.newRecord;
            final senderId = newRecord['sender_id'] as String?;
            final conversationId = newRecord['conversation_id'] as String?;

            // 1. DO NOT show notification to the SENDER. Sender is current user.
            if (senderId == null || senderId == currentUser.id) {
              return;
            }

            // 2. Verify that the current user is the RECEIVER in this conversation.
            if (conversationId != null) {
              final conversationData = await _supabase
                  .from('conversations')
                  .select('user_one, user_two')
                  .eq('id', conversationId)
                  .maybeSingle();

              if (conversationData != null) {
                final userOne = conversationData['user_one'] as String?;
                final userTwo = conversationData['user_two'] as String?;

                // Only show if the current logged-in user is one of the participants
                if (currentUser.id != userOne && currentUser.id != userTwo) {
                  return;
                }
              }
            }

            final body = newRecord['body'] as String? ?? '';

            // Fetch sender's username
            final senderData = await _supabase
                .from('users')
                .select('username')
                .eq('id', senderId)
                .maybeSingle();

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

  /// Cancels Supabase Realtime chat message notification listener.
  static void stopListening() {
    if (_messageChannel != null) {
      _supabase.removeChannel(_messageChannel!);
      _messageChannel = null;
    }
  }
}

/// Settings and testing screen for chat message system notifications.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _notificationsEnabled = true;

  @override
  void initState() {
    super.initState();
    initNotifications();
    ChatNotificationService.listenForIncomingMessages();
  }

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

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Test incoming message notification received! Check your notification bar.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chat Notifications')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
            const SizedBox(height: 16),
            const Text(
              'Receive instant system notifications in your device notification shade whenever another campus member sends you a message.',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 24),
            SwitchListTile(
              title: const Text('Enable Chat Notifications'),
              subtitle: const Text('Get notified when receiving incoming messages'),
              value: _notificationsEnabled,
              onChanged: (bool value) {
                setState(() {
                  _notificationsEnabled = value;
                });
                if (value) {
                  ChatNotificationService.listenForIncomingMessages();
                } else {
                  ChatNotificationService.stopListening();
                }
              },
            ),
            const Divider(height: 32),
            ElevatedButton.icon(
              onPressed: _triggerTestNotification,
              icon: const Icon(Icons.notifications_active),
              label: const Text('Simulate Incoming Message Notification'),
              style: ElevatedButton.styleFrom(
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
