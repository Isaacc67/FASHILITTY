class MaintenanceReport {
  MaintenanceReport({
    required this.id,
    required this.title,
    required this.location,
    required this.category,
    required this.description,
    DateTime? submittedAt,
    this.status = 'Submitted',
    this.priority = 'Unassessed',
    this.assignedTechnician = 'Unassigned',
    this.hasPhoto = false,
  }) : submittedAt = submittedAt ?? DateTime.now();

  final String id;
  final String title;
  final String location;
  final String category;
  final String description;
  final DateTime submittedAt;
  String status;
  String priority;
  String assignedTechnician;
  final bool hasPhoto;

  MaintenanceReport copy() {
    return MaintenanceReport(
      id: id,
      title: title,
      location: location,
      category: category,
      description: description,
      submittedAt: submittedAt,
      status: status,
      priority: priority,
      assignedTechnician: assignedTechnician,
      hasPhoto: hasPhoto,
    );
  }

  String get submittedDateLabel {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${submittedAt.day} ${months[submittedAt.month - 1]} ${submittedAt.year}';
  }
}
