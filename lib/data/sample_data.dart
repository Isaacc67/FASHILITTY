import '../models/maintenance_report.dart';

final List<MaintenanceReport> sampleReports = [
  MaintenanceReport(
    id: 'TC-1001',
    title: 'Air conditioner not working',
    location: 'Block A - Room A204',
    category: 'Electrical',
    description: 'The air conditioner does not turn on.',
    status: 'In Progress',
    priority: 'High',
    assignedTechnician: 'Aiman (Electrical)',
    submittedAt: DateTime(2026, 11, 18),
  ),
  MaintenanceReport(
    id: 'TC-1002',
    title: 'Broken classroom chair',
    location: 'Block C - Room C101',
    category: 'Furniture',
    description: 'One chair has a broken leg and is unsafe to use.',
    status: 'Resolved',
    priority: 'Medium',
    assignedTechnician: 'Farah (General)',
    submittedAt: DateTime(2026, 11, 17),
  ),
];
