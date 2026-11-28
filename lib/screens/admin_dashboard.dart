import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import '../models/maintenance_report.dart';
import '../models/technician.dart';
import '../services/users/technician_repository.dart';
import 'profile_screen.dart';
import 'technician_management.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({
    required this.reports,
    required this.technicianRepository,
    super.key,
    this.user,
    this.onLogout,
  });

  final List<MaintenanceReport> reports;
  final TechnicianRepository technicianRepository;
  final AppUser? user;
  final VoidCallback? onLogout;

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
  final List<Technician> _technicians = [];
  bool _techniciansLoading = true;
  String? _techniciansError;

  @override
  void initState() {
    super.initState();
    _loadTechnicians();
  }

  Future<void> _loadTechnicians() async {
    try {
      final technicians = await widget.technicianRepository.fetchTechnicians();
      if (!mounted) return;
      setState(() {
        _technicians
          ..clear()
          ..addAll(technicians);
        _techniciansError = null;
        _techniciansLoading = false;
      });
    } on TechnicianRepositoryException catch (error) {
      if (!mounted) return;
      setState(() {
        _techniciansError = error.message;
        _techniciansLoading = false;
      });
    }
  }

  List<String> _technicianOptions(String currentTechnician) {
    return [
      'Unassigned',
      for (final technician in _technicians)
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
          technicians: _technicians,
          technicianRepository: widget.technicianRepository,
          reports: widget.reports,
        ),
      ),
    );

    if (mounted) {
      await _loadTechnicians();
    }
  }

  Future<void> _manageReport(MaintenanceReport report) async {
    final strings = AppLocalizations.of(context);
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
                      strings.t('manageReport'),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(report.title),
                    const SizedBox(height: 20),
                    DropdownButtonFormField<String>(
                      initialValue: selectedPriority,
                      decoration: InputDecoration(
                        labelText: strings.t('priority'),
                      ),
                      items: _priorities
                          .map(
                            (priority) => DropdownMenuItem(
                              value: priority,
                              child: Text(strings.dataLabel(priority)),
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
                      decoration: InputDecoration(
                        labelText: strings.t('assignedTechnician'),
                      ),
                      items: _technicianOptions(selectedTechnician)
                          .map(
                            (technician) => DropdownMenuItem(
                              value: technician,
                              child: Text(strings.dataLabel(technician)),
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
                      decoration: InputDecoration(
                        labelText: strings.t('status'),
                      ),
                      items: _statuses
                          .map(
                            (status) => DropdownMenuItem(
                              value: status,
                              child: Text(strings.dataLabel(status)),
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
                      child: Text(strings.t('saveChanges')),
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
          .showSnackBar(SnackBar(content: Text(strings.t('changesSaved'))));
    }
  }

  void _openProfile() {
    final user = widget.user;
    final onLogout = widget.onLogout;
    if (user == null || onLogout == null) return;
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => ProfileScreen(user: user, onLogout: onLogout),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final openCount = widget.reports
        .where((report) => report.status != 'Resolved')
        .length;
    final availableTechnicianCount = _technicians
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
        title: Text(strings.t('administratorDashboard')),
        actions: [
          if (widget.onLogout != null)
            IconButton(
              onPressed: _openProfile,
              tooltip: strings.t('openProfile'),
              icon: const Icon(Icons.account_circle_outlined),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.user != null) ...[
            Text(
              strings.t('welcome', {'name': widget.user!.fullName}),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text(
              '${widget.user!.institutionalId} · '
              '${strings.t('roleAdministrator')}',
            ),
            const SizedBox(height: 20),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.t('reportCounts', {
                        'open': openCount,
                        'total': widget.reports.length,
                        'available': availableTechnicianCount,
                      }),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_techniciansLoading) const LinearProgressIndicator(),
          if (_techniciansError != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  strings.t('techniciansLoadError', {
                    'error': _techniciansError!,
                  }),
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            strings.t('maintenanceReports'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final filter in _filters)
                ChoiceChip(
                  label: Text(strings.dataLabel(filter)),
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
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(strings.t('noReportsFilter')),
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
                          Text(strings.t('edit')),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${report.id} · '
                        '${report.submittedDateLabelFor(strings.locale.languageCode)}',
                      ),
                      Text(
                        '${report.location} · '
                        '${strings.dataLabel(report.category)}',
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Chip(label: Text(strings.dataLabel(report.priority))),
                          Chip(label: Text(strings.dataLabel(report.status))),
                        ],
                      ),
                      Text(
                        strings.t('assignedTo', {
                          'name': strings.dataLabel(report.assignedTechnician),
                        }),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _manageTechnicians,
            child: Text(strings.t('manageTechnicians')),
          ),
        ],
      ),
    );
  }
}
