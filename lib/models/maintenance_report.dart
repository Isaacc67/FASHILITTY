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
    this.databaseId,
    this.assignedTechnicianId,
    this.reporterId,
    this.evidencePath,
    this.dueAt,
    this.isEscalated = false,
    this.strikeIssued = false,
  }) : submittedAt = submittedAt ?? DateTime.now();

  final String id;
  final String title;
  String location;
  String category;
  final String description;
  final DateTime submittedAt;
  String status;
  String priority;
  String assignedTechnician;
  final String? databaseId;
  String? assignedTechnicianId;
  final String? reporterId;
  String? evidencePath;
  DateTime? dueAt;
  bool isEscalated;
  bool strikeIssued;

  bool get isOpen => status != 'Resolved' && status != 'Rejected';
  int get number => int.tryParse(id.split('-').last) ?? 0;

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
      databaseId: databaseId,
      assignedTechnicianId: assignedTechnicianId,
      reporterId: reporterId,
      evidencePath: evidencePath,
      dueAt: dueAt,
      isEscalated: isEscalated,
      strikeIssued: strikeIssued,
    );
  }

  String get submittedDateLabel {
    return submittedDateLabelFor('en');
  }

  String submittedDateLabelFor(String languageCode) {
    const englishMonths = [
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
    const malayMonths = [
      'Jan',
      'Feb',
      'Mac',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Ogo',
      'Sep',
      'Okt',
      'Nov',
      'Dis',
    ];
    if (languageCode == 'zh') {
      return '${submittedAt.year}年${submittedAt.month}月${submittedAt.day}日';
    }
    final months = languageCode == 'ms' ? malayMonths : englishMonths;
    return '${submittedAt.day} ${months[submittedAt.month - 1]} ${submittedAt.year}';
  }
}
