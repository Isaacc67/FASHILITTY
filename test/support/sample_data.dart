import 'package:tarcare/models/maintenance_report.dart';

final List<MaintenanceReport> sampleReports = [
  MaintenanceReport(
    id: 'FASH-001001',
    databaseId: 'sample-1001',
    title: 'Air conditioner rosak',
    location: 'H206',
    category: 'Electrical',
    description: 'The air conditioner does not turn on.',
    status: 'In Progress',
    priority: 'High',
    assignedTechnician: 'Unassigned',
    submittedAt: DateTime(2026, 11, 18),
  ),
  MaintenanceReport(
    id: 'FASH-001002',
    databaseId: 'sample-1002',
    title: 'Broken classroom chair',
    location: 'D303E',
    category: 'Furniture',
    description: 'One chair has a broken leg and is unsafe to use.',
    status: 'Resolved',
    priority: 'Medium',
    assignedTechnician: 'Unassigned',
    submittedAt: DateTime(2026, 11, 17),
  ),
];
