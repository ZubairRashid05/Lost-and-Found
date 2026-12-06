import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:lost_and_found/main.dart';
import 'package:lost_and_found/pages/chat_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Global local notification plugin instance.
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
FlutterLocalNotificationsPlugin();

// Initializes local notification settings for Android and iOS.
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

        final recipientId = parts.length > 2 ? parts[2] : '';
        if (senderId.isNotEmpty &&
            recipientId == Supabase.instance.client.auth.currentUser?.id) {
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

// Displays a system local push notification for an incoming chat message.
Future<void> showChatNotification({
  required int notificationId,
  required String senderName,
  required String messageBody,
  String? conversationId,
  String? senderId,
  String? recipientId,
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

  final accountId = recipientId ?? Supabase.instance.client.auth.currentUser?.id;
  final payload = '${conversationId ?? ''}|${senderId ?? ''}|${accountId ?? ''}';

  await flutterLocalNotificationsPlugin.show(
    notificationId,
    'Message from $senderName',
    textDisplay,
    details,
    payload: payload,
  );
}

// Service managing Supabase Realtime listeners for incoming message system notifications.
class ChatNotificationService {
  static final _supabase = Supabase.instance.client;
  static RealtimeChannel? _messageChannel;
  static String? _accountId;
  static int _channelId = 0;
  static Future<void> _pendingSync = Future<void>.value();
  static bool _enabled = true;

  static bool get enabled => _enabled;

  // Starts the app-wide listener for changes to the signed-in account.
  static void start() {
    _supabase.auth.onAuthStateChange.listen(
          (_) { _syncAccount(); },
      onError: (Object error) => debugPrint('Notification auth error: $error'),
    );
    _syncAccount();
  }

  static void setEnabled(bool enabled) {
    _enabled = enabled;
    _syncAccount();
  }

  static void _syncAccount() {
    final accountId = _supabase.auth.currentUser?.id;
    _pendingSync = _pendingSync.then((_) async {
      final accountChanged = _accountId != accountId;
      if (accountChanged || !_enabled) {
        final previousChannel = _messageChannel;
        _messageChannel = null;
        if (accountChanged && _accountId != null) {
          await flutterLocalNotificationsPlugin.cancelAll();
        }
        _accountId = accountId;
        if (previousChannel != null) {
          await _supabase.removeChannel(previousChannel);
        }
      }

      if (!_enabled ||
          accountId == null ||
          accountId != _supabase.auth.currentUser?.id ||
          _messageChannel != null) {
        return;
      }

      final channel = _supabase.channel('public:messages_notifications:${++_channelId}');
      _messageChannel = channel;
      channel.onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'messages',
        callback: (payload) async {
          bool isActive() =>
              _enabled &&
                  identical(_messageChannel, channel) &&
                  _supabase.auth.currentUser?.id == accountId;

          final message = payload.newRecord;
          final senderId = message['sender_id'] as String?;
          final conversationId = message['conversation_id'] as String?;
          if (!isActive() ||
              senderId == null ||
              senderId == accountId ||
              conversationId == null) {
            return;
          }

          try {
            final conversation = await _supabase
                .from('conversations')
                .select('user_one, user_two')
                .eq('id', conversationId)
                .maybeSingle();
            if (!isActive() ||
                (conversation?['user_one'] != accountId &&
                    conversation?['user_two'] != accountId)) {
              return;
            }

            final sender = await _supabase
                .from('users')
                .select('username')
                .eq('id', senderId)
                .maybeSingle();
            if (!isActive()) return;

            await showChatNotification(
              notificationId: DateTime.now().millisecondsSinceEpoch ~/ 1000,
              senderName: sender?['username'] as String? ?? 'Campus Member',
              messageBody: message['body'] as String? ?? '',
              conversationId: conversationId,
              senderId: senderId,
              recipientId: accountId,
            );
          } catch (error) {
            debugPrint('Could not deliver chat notification: $error');
          }
        },
      ).subscribe();
    }).catchError((Object error) {
      debugPrint('Could not update chat notification listener: $error');
    });
  }
}

// Settings and testing screen for chat message system notifications.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _notificationsEnabled = ChatNotificationService.enabled;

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
                ChatNotificationService.setEnabled(value);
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
