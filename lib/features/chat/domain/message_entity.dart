class MessageEntity {
  final String id;
  final String tripId;
  final String userId;
  final String userName;
  final String? userAvatarUrl;
  final String content;
  final String messageType; // 'text' | 'system'
  final DateTime createdAt;

  /// Sent optimistically and not yet confirmed by the server.
  final bool isPending;

  /// Failed to send.
  final bool isFailed;

  const MessageEntity({
    required this.id,
    required this.tripId,
    required this.userId,
    required this.userName,
    this.userAvatarUrl,
    required this.content,
    this.messageType = 'text',
    required this.createdAt,
    this.isPending = false,
    this.isFailed = false,
  });

  bool isFromUser(String currentUserId) => userId == currentUserId;
  bool get isSystem => messageType == 'system';

  MessageEntity copyWith({bool? isPending, bool? isFailed}) => MessageEntity(
        id: id,
        tripId: tripId,
        userId: userId,
        userName: userName,
        userAvatarUrl: userAvatarUrl,
        content: content,
        messageType: messageType,
        createdAt: createdAt,
        isPending: isPending ?? this.isPending,
        isFailed: isFailed ?? this.isFailed,
      );
}
