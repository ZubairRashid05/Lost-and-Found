class Conversation {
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

  final String id;
  final String userOne;
  final String userTwo;
  final String? productId;
  final String productName;
  final String senderName;
  final bool isAdminMessage;
  final bool productDeleted;
  final String? deletedProductName;
  final DateTime? createdAt;
  final DateTime? latestMessageAt;
  final DateTime? latestIncomingMessageAt;

  static int compareByLatestMessage(Conversation a, Conversation b) {
    final aMessage = a.latestMessageAt;
    final bMessage = b.latestMessageAt;
    if (aMessage == null && bMessage != null) return 1;
    if (aMessage != null && bMessage == null) return -1;

    final aTime = aMessage ?? a.createdAt;
    final bTime = bMessage ?? b.createdAt;
    final byTime = (bTime?.microsecondsSinceEpoch ?? 0).compareTo(
      aTime?.microsecondsSinceEpoch ?? 0,
    );
    return byTime == 0 ? a.id.compareTo(b.id) : byTime;
  }

  String otherUserId(String currentUserId) {
    return userOne == currentUserId ? userTwo : userOne;
  }
}
