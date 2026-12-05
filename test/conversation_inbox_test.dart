import 'package:flutter_test/flutter_test.dart';
import 'package:lost_and_found/model/conversation.dart';
import 'package:lost_and_found/services/conversation_read_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sorts by message time and places empty conversations last', () {
    final first = DateTime.utc(2026, 12, 1);
    final second = DateTime.utc(2026, 12, 2);
    final third = DateTime.utc(2026, 12, 3);
    final conversations = [
      Conversation(id: 'empty', userOne: 'a', userTwo: 'b', createdAt: third),
      Conversation(
        id: 'received',
        userOne: 'a',
        userTwo: 'b',
        latestMessageAt: first,
        latestIncomingMessageAt: first,
      ),
      Conversation(
        id: 'sent',
        userOne: 'a',
        userTwo: 'b',
        latestMessageAt: second,
        latestIncomingMessageAt: first,
      ),
    ]..sort(Conversation.compareByLatestMessage);

    expect(conversations.map((item) => item.id), ['sent', 'received', 'empty']);
  });

  test(
    'read status stays local to each account and never moves backwards',
    () async {
      SharedPreferences.setMockInitialValues({});
      final readState = await ConversationReadState.load();
      final first = DateTime.utc(2026, 12, 1);
      final second = DateTime.utc(2026, 12, 2);

      expect(readState.hasUnread('a', 'thread', null), isFalse);
      expect(readState.hasUnread('a', 'thread', first), isTrue);
      await readState.markRead('a', 'thread', first);
      expect(readState.hasUnread('a', 'thread', first), isFalse);
      expect(readState.hasUnread('b', 'thread', first), isTrue);
      expect(readState.hasUnread('a', 'thread', second), isTrue);

      await readState.markRead('a', 'thread', second);
      await readState.markRead('a', 'thread', first);
      final reloadedState = await ConversationReadState.load();
      expect(reloadedState.hasUnread('a', 'thread', second), isFalse);
    },
  );
}
