import 'package:material_ui/material_ui.dart';

import '../models/maintenance_report.dart';
import '../models/technician.dart';
import 'technician_management_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({
    required this.reports,
    required this.technicians,
    super.key,
  });

  final List<MaintenanceReport> reports;
  final List<Technician> technicians;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  static const _statuses = [
    'Submitted',
    'Under Review',
    'In Progress',
    'Resolved',
  ];
  static const _priorities = ['Unassessed', 'Low', 'Medium', 'High'];
  static const _filters = [
    'All',
    'Submitted',
    'In Progress',
    'High',
    'Resolved',
  ];

  String _selectedFilter = 'All';

  List<String> _technicianOptions(String currentTechnician) {
    return [
      'Unassigned',
      for (final technician in widget.technicians)
        if (technician.isAvailable ||
            technician.assignmentLabel == currentTechnician)
          technician.assignmentLabel,
    ];
  }

  Future<void> _manageTechnicians() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => TechnicianManagementScreen(
          technicians: widget.technicians,
          reports: widget.reports,
        ),
      ),
    );

    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _manageReport(MaintenanceReport report) async {
    var selectedStatus = report.status;
    var selectedPriority = report.priority;
    var selectedTechnician = report.assignedTechnician;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  20,
                  20,
                  20 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Manage Report',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(report.title),
                    const SizedBox(height: 20),
                    DropdownButtonFormField<String>(
                      initialValue: selectedPriority,
                      decoration: const InputDecoration(labelText: 'Priority'),
                      items: _priorities
                          .map(
                            (priority) => DropdownMenuItem(
                              value: priority,
                              child: Text(priority),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setSheetState(() => selectedPriority = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedTechnician,
                      decoration: const InputDecoration(
                        labelText: 'Assigned technician',
                      ),
                      items: _technicianOptions(selectedTechnician)
                          .map(
                            (technician) => DropdownMenuItem(
                              value: technician,
                              child: Text(technician),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setSheetState(() => selectedTechnician = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedStatus,
                      decoration: const InputDecoration(labelText: 'Status'),
                      items: _statuses
                          .map(
                            (status) => DropdownMenuItem(
                              value: status,
                              child: Text(status),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setSheetState(() => selectedStatus = value);
                        }
                      },
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: () {
                        report.priority = selectedPriority;
                        report.assignedTechnician = selectedTechnician;
                        report.status = selectedStatus;
                        Navigator.pop(context, true);
                      },
                      child: const Text('Save Changes'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (saved == true && mounted) {
      setState(() {});
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Changes saved.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final openCount = widget.reports
        .where((report) => report.status != 'Resolved')
        .length;
    final availableTechnicianCount = widget.technicians
        .where((technician) => technician.isAvailable)
        .length;
    final displayedReports = widget.reports.where((report) {
      return switch (_selectedFilter) {
        'Submitted' => report.status == 'Submitted',
        'In Progress' => report.status == 'In Progress',
        'High' => report.priority == 'High',
        'Resolved' => report.status == 'Resolved',
        _ => true,
      };
    }).toList();

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: 72,
        leading: TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Back'),
        ),
        title: const Text('Administrator Dashboard'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '$openCount open · ${widget.reports.length} total reports\n'
                      '$availableTechnicianCount technicians available',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Maintenance Reports',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final filter in _filters)
                ChoiceChip(
                  label: Text(filter),
                  selected: _selectedFilter == filter,
                  onSelected: (_) {
                    setState(() {
                      _selectedFilter = filter;
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (displayedReports.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('No reports match this filter.'),
              ),
            ),
          for (final report in displayedReports)
            Card(
              child: InkWell(
                onTap: () => _manageReport(report),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              report.title,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          const Text('Edit'),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('${report.id} · ${report.submittedDateLabel}'),
                      Text('${report.location} · ${report.category}'),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Chip(label: Text(report.priority)),
                          Chip(label: Text(report.status)),
                        ],
                      ),
                      Text('Assigned to: ${report.assignedTechnician}'),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _manageTechnicians,
            child: const Text('Manage Technicians'),
          ),
        ],
      ),
    );
  }
}
