// Class that holds one chat message
class Message {
  // Message constructor
  const Message({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    required this.createdAt,
    this.imageUrl,
  });

  // String variable for the message Id
  final String id;
  // String variable for the chat Id
  final String conversationId;
  // String variable for the sender's Id
  final String senderId;
  // String variable for the message text
  final String body;
  // DateTime variable for when the message was sent
  final DateTime createdAt;
  // String variable for the attached photo link
  final String? imageUrl;

  // Function to build a message from a Supabase row
  factory Message.fromMap(Map<String, dynamic> map) {
    return Message(
      id: map['id'] as String,
      conversationId: map['conversation_id'] as String,
      senderId: map['sender_id'] as String,
      body: map['body'] as String? ?? '',
      imageUrl: map['image_url'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
