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

  String otherUserId(String currentUserId) {
    return userOne == currentUserId ? userTwo : userOne;
  }
}
