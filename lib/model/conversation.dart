// Class that holds chat details
class Conversation {
  // Conversation constructor
  const Conversation({
    required this.id,
    required this.userOne,
    required this.userTwo,
    this.productId,
    this.productName = 'Conversation',
    this.senderName = 'No messages yet',
    this.isAdminMessage = false,
    this.productDeleted = false,
    this.deletedProductName,
    this.createdAt,
    this.latestMessageAt,
    this.latestIncomingMessageAt,
  });

  // String variable for the chat Id
  final String id;
  // String variable for user one's Id
  final String userOne;
  // String variable for user two's Id
  final String userTwo;
  // String variable for the linked post's Id
  final String? productId;
  // String variable for the post title in the inbox
  final String productName;
  // String variable for the first sender's name
  final String senderName;
  // Boolean variable for whether the chat has an admin message
  final bool isAdminMessage;
  // Boolean variable for whether the post was deleted
  final bool productDeleted;
  // String variable for the deleted post's title
  final String? deletedProductName;
  // DateTime variable for when the chat started
  final DateTime? createdAt;
  // DateTime variable for when the last message was sent
  final DateTime? latestMessageAt;
  // DateTime variable for when the last reply came in
  final DateTime? latestIncomingMessageAt;

  // Function to sort chats by their latest message
  static int compareByLatestMessage(Conversation a, Conversation b) {
    // DateTime variable for the first chat's last message time
    final aMessage = a.latestMessageAt;
    final bMessage = b.latestMessageAt;
    // Show chats with messages first
    if (aMessage == null && bMessage != null) return 1;
    if (aMessage != null && bMessage == null) return -1;

    // DateTime variable for the first chat's last message time or start time
    final aTime = aMessage ?? a.createdAt;
    final bTime = bMessage ?? b.createdAt;
    // Integer variable for sorting newer chats first
    final byTime = (bTime?.microsecondsSinceEpoch ?? 0).compareTo(
      aTime?.microsecondsSinceEpoch ?? 0,
    );
    // Break ties using the chat Ids
    return byTime == 0 ? a.id.compareTo(b.id) : byTime;
  }

  // Function to get the other user's Id
  String otherUserId(String currentUserId) {
    return userOne == currentUserId ? userTwo : userOne;
  }
}
