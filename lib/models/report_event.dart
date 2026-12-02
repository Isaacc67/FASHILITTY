class ReportEvent {
  const ReportEvent({
    required this.id,
    required this.type,
    required this.status,
    required this.createdAt,
    this.note,
    this.actorName,
  });

  final String id;
  final String type;
  final String status;
  final String? note;
  final String? actorName;
  final DateTime createdAt;
}
