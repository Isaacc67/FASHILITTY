class AppNotification {
  const AppNotification({
    required this.id,
    required this.recipientId,
    required this.type,
    required this.createdAt,
    this.reportDatabaseId,
    this.reportNumber,
    this.reportTitle,
    this.status,
    this.actorName,
    this.commentBody,
    this.moderationReason,
    this.moderationDeadline,
    this.readAt,
  });

  final String id;
  final String recipientId;
  final String type;
  final DateTime createdAt;
  final String? reportDatabaseId;
  final String? reportNumber;
  final String? reportTitle;
  final String? status;
  final String? actorName;
  final String? commentBody;
  final String? moderationReason;
  final DateTime? moderationDeadline;
  final DateTime? readAt;

  bool get isRead => readAt != null;

  AppNotification copyWith({DateTime? readAt}) {
    return AppNotification(
      id: id,
      recipientId: recipientId,
      type: type,
      createdAt: createdAt,
      reportDatabaseId: reportDatabaseId,
      reportNumber: reportNumber,
      reportTitle: reportTitle,
      status: status,
      actorName: actorName,
      commentBody: commentBody,
      moderationReason: moderationReason,
      moderationDeadline: moderationDeadline,
      readAt: readAt ?? this.readAt,
    );
  }
}
