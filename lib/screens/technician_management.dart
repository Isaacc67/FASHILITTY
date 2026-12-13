import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/maintenance_report.dart';
import '../models/technician.dart';
import '../services/reports/report_repository.dart';
import '../services/users/technician_repository.dart';
import '../widgets/navigation/floating_dashboard_chrome.dart';

class TechnicianManagementScreen extends StatefulWidget {
  const TechnicianManagementScreen({
    required this.technicians,
    required this.reports,
    required this.technicianRepository,
    required this.reportRepository,
    super.key,
    this.embedded = false,
  });

  final List<Technician> technicians;
  final List<MaintenanceReport> reports;
  final TechnicianRepository technicianRepository;
  final ReportRepository reportRepository;
  final bool embedded;

  @override
  State<TechnicianManagementScreen> createState() =>
      _TechnicianManagementScreenState();
}

class _TechnicianManagementScreenState
    extends State<TechnicianManagementScreen> {
  final _searchController = TextEditingController();
  String _filter = 'All';
  String _sort = 'Least busy';

  int get _activeFilterCount =>
      (_filter == 'All' ? 0 : 1) + (_sort == 'Least busy' ? 0 : 1);

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<MaintenanceReport> _activeReportsFor(Technician technician) => widget
      .reports
      .where(
        (report) =>
            report.assignedTechnicianId == technician.id &&
            report.status != 'Resolved' &&
            report.status != 'Rejected',
      )
      .toList();

  int _overdueCount(Technician technician) => _activeReportsFor(technician)
      .where(
        (report) =>
            report.dueAt != null && report.dueAt!.isBefore(DateTime.now()),
      )
      .length;

  List<Technician> get _displayedTechnicians {
    final query = _searchController.text.trim().toLowerCase();
    final result = widget.technicians.where((technician) {
      final activeCount = _activeReportsFor(technician).length;
      final matchesSearch =
          query.isEmpty ||
          technician.name.toLowerCase().contains(query) ||
          technician.institutionalId.toLowerCase().contains(query) ||
          technician.specialty.toLowerCase().contains(query);
      final matchesFilter = switch (_filter) {
        'Available' => technician.isActive && technician.isAvailable,
        'Unavailable' => technician.isActive && !technician.isAvailable,
        'Inactive' => !technician.isActive,
        'Overloaded' => activeCount >= 4,
        'Overdue' => _overdueCount(technician) > 0,
        _ => true,
      };
      return matchesSearch && matchesFilter;
    }).toList();
    result.sort((a, b) {
      return switch (_sort) {
        'Most busy' => _activeReportsFor(
          b,
        ).length.compareTo(_activeReportsFor(a).length),
        'Name' => a.name.compareTo(b.name),
        _ => _activeReportsFor(a).length.compareTo(_activeReportsFor(b).length),
      };
    });
    return result;
  }

  Future<void> _openTechnician(Technician technician) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => TechnicianDetailScreen(
          technician: technician,
          reports: widget.reports,
          technicianRepository: widget.technicianRepository,
          reportRepository: widget.reportRepository,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _addTechnician() async {
    final result = await showModalBottomSheet<_TechnicianFormValue>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const _TechnicianFormSheet(),
    );
    if (result == null) return;
    try {
      final technician = await widget.technicianRepository.createTechnician(
        institutionalId: result.staffId,
        name: result.name,
        phone: result.phone,
        specialty: result.specialty,
      );
      if (!mounted) return;
      setState(() => widget.technicians.add(technician));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).t('changesSaved'))),
      );
    } on TechnicianRepositoryException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _showFilters() async {
    final strings = AppLocalizations.of(context);
    var filter = _filter;
    var sort = _sort;
    final selected = await showModalBottomSheet<({String filter, String sort})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                strings.t('filterTechnicians'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(strings.t('filterTechniciansHelp')),
              const SizedBox(height: 20),
              Text(
                strings.t('availability'),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 9),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final value in const [
                    'All',
                    'Available',
                    'Unavailable',
                    'Inactive',
                    'Overloaded',
                    'Overdue',
                  ])
                    FilterChip(
                      label: Text(strings.dataLabel(value)),
                      selected: filter == value,
                      showCheckmark: false,
                      onSelected: (_) => setSheetState(() => filter = value),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                strings.t('sortBy'),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 9),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final value in const ['Least busy', 'Most busy', 'Name'])
                    FilterChip(
                      label: Text(strings.dataLabel(value)),
                      selected: sort == value,
                      showCheckmark: false,
                      onSelected: (_) => setSheetState(() => sort = value),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setSheetState(() {
                        filter = 'All';
                        sort = 'Least busy';
                      }),
                      child: Text(strings.t('clearFilters')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      key: const Key('apply-technician-filters'),
                      onPressed: () => Navigator.pop(sheetContext, (
                        filter: filter,
                        sort: sort,
                      )),
                      child: Text(strings.t('applyFilters')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (selected != null && mounted) {
      setState(() {
        _filter = selected.filter;
        _sort = selected.sort;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final available = widget.technicians
        .where((item) => item.isActive && item.isAvailable)
        .length;
    final overloaded = widget.technicians
        .where((item) => _activeReportsFor(item).length >= 4)
        .length;
    final content = SafeArea(
      bottom: !widget.embedded,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          widget.embedded ? 28 : 16,
          20,
          widget.embedded
              ? FloatingBottomBarFrame.bodyBottomPadding(context)
              : 32,
        ),
        children: [
          if (widget.embedded) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    strings.t('technicians'),
                    style: Theme.of(context).textTheme.displaySmall
                        ?.copyWith(color: colors.onSurface),
                  ),
                ),
                IconButton.filled(
                  key: const Key('add-technician'),
                  onPressed: _addTechnician,
                  tooltip: strings.t('addTechnician'),
                  icon: const Icon(Icons.add_rounded),
                  style: IconButton.styleFrom(
                    minimumSize: const Size.square(52),
                    maximumSize: const Size.square(52),
                    padding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _TeamStat(
                  value: widget.technicians.length,
                  label: strings.t('total'),
                ),
                const SizedBox(width: 8),
                _TeamStat(value: available, label: strings.t('available')),
                const SizedBox(width: 8),
                _TeamStat(value: overloaded, label: strings.t('overloaded')),
              ],
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            key: const Key('technician-search'),
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            style: TextStyle(color: colors.onSurface),
            decoration: InputDecoration(
              hintText: strings.t('searchTechnicians'),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: IconButton(
                key: const Key('technician-filter'),
                onPressed: _showFilters,
                icon: _activeFilterCount == 0
                    ? const Icon(Icons.tune_rounded)
                    : Badge.count(
                        count: _activeFilterCount,
                        child: const Icon(Icons.tune_rounded),
                      ),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(99),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (widget.technicians.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(strings.t('noTechnicians')),
              ),
            )
          else if (_displayedTechnicians.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                strings.t('noTechniciansFilter'),
                textAlign: TextAlign.center,
              ),
            )
          else
            for (final technician in _displayedTechnicians) ...[
              _TechnicianTeamCard(
                technician: technician,
                activeReports: _activeReportsFor(technician),
                overdueCount: _overdueCount(technician),
                onTap: () => _openTechnician(technician),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
    if (widget.embedded) return content;
    return Scaffold(body: content);
  }
}

class _TeamStat extends StatelessWidget {
  const _TeamStat({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$value',
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(color: colors.onSurface),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TechnicianTeamCard extends StatelessWidget {
  const _TechnicianTeamCard({
    required this.technician,
    required this.activeReports,
    required this.overdueCount,
    required this.onTap,
  });

  final Technician technician;
  final List<MaintenanceReport> activeReports;
  final int overdueCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final workload = (activeReports.length / 4).clamp(0.0, 1.0);
    return Material(
      key: Key('technician-card-${technician.id}'),
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 25,
                    backgroundColor: colors.primaryContainer,
                    child: Text(
                      technician.name
                          .split(RegExp(r'\s+'))
                          .where((part) => part.isNotEmpty)
                          .take(2)
                          .map((part) => part[0])
                          .join()
                          .toUpperCase(),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          technician.name,
                          style: TextStyle(
                            color: colors.onSurface,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          technician.institutionalId,
                          style: TextStyle(color: colors.onSurface),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: colors.outline),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _ManagementPill(
                    label: strings.dataLabel(technician.specialty),
                    icon: Icons.build_outlined,
                    backgroundColor: colors.primaryContainer,
                  ),
                  _ManagementPill(
                    label: !technician.isActive
                        ? strings.t('inactive')
                        : technician.isAvailable
                        ? strings.t('available')
                        : strings.t('unavailable'),
                    icon: !technician.isActive
                        ? Icons.person_off_outlined
                        : technician.isAvailable
                        ? Icons.check_circle_outline_rounded
                        : Icons.pause_circle_outline_rounded,
                    backgroundColor: technician.isActive
                        ? colors.surface
                        : colors.errorContainer,
                  ),
                  if (overdueCount > 0)
                    _ManagementPill(
                      label: strings.t('overdueJobsCount', {
                        'count': overdueCount,
                      }),
                      icon: Icons.warning_amber_rounded,
                      backgroundColor: colors.errorContainer,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.t('activeJobsCount', {
                        'count': activeReports.length,
                      }),
                      style: TextStyle(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${activeReports.length}/4',
                    style: TextStyle(color: colors.onSurface),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: workload,
                minHeight: 7,
                borderRadius: BorderRadius.circular(99),
                color: workload >= 1 ? colors.error : colors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ManagementPill extends StatelessWidget {
  const _ManagementPill({
    required this.label,
    required this.icon,
    required this.backgroundColor,
  });

  final String label;
  final IconData icon;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class TechnicianDetailScreen extends StatefulWidget {
  const TechnicianDetailScreen({
    required this.technician,
    required this.reports,
    required this.technicianRepository,
    required this.reportRepository,
    super.key,
  });

  final Technician technician;
  final List<MaintenanceReport> reports;
  final TechnicianRepository technicianRepository;
  final ReportRepository reportRepository;

  @override
  State<TechnicianDetailScreen> createState() => _TechnicianDetailScreenState();
}

class _TechnicianDetailScreenState extends State<TechnicianDetailScreen> {
  List<MaintenanceReport> get _active => widget.reports
      .where(
        (report) =>
            report.assignedTechnicianId == widget.technician.id &&
            report.status != 'Resolved' &&
            report.status != 'Rejected',
      )
      .toList();

  List<MaintenanceReport> get _completed => widget.reports
      .where(
        (report) =>
            report.assignedTechnicianId == widget.technician.id &&
            report.status == 'Resolved',
      )
      .toList();

  Future<void> _setAvailability(bool value) async {
    final previous = widget.technician.isAvailable;
    setState(() => widget.technician.isAvailable = value);
    try {
      await widget.technicianRepository.updateTechnician(widget.technician);
    } on TechnicianRepositoryException catch (error) {
      if (!mounted) return;
      setState(() => widget.technician.isAvailable = previous);
      _showError(error.message);
    }
  }

  Future<void> _editTechnician() async {
    final result = await showModalBottomSheet<_TechnicianFormValue>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) =>
          _TechnicianFormSheet(technician: widget.technician),
    );
    if (result == null) return;
    final previousName = widget.technician.name;
    final previousStaffId = widget.technician.institutionalId;
    final previousPhone = widget.technician.phone;
    final previous = widget.technician.specialty;
    widget.technician
      ..name = result.name
      ..institutionalId = result.staffId
      ..phone = result.phone
      ..specialty = result.specialty;
    try {
      await widget.technicianRepository.updateTechnician(widget.technician);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).t('changesSaved'))),
      );
    } on TechnicianRepositoryException catch (error) {
      widget.technician
        ..name = previousName
        ..institutionalId = previousStaffId
        ..phone = previousPhone
        ..specialty = previous;
      if (mounted) _showError(error.message);
    }
  }

  Future<void> _toggleActive() async {
    final strings = AppLocalizations.of(context);
    if (widget.technician.isActive && _active.isNotEmpty) {
      _showError(strings.t('technicianHasActiveReports'));
      return;
    }
    final activating = !widget.technician.isActive;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          strings.t(
            activating ? 'reactivateTechnician' : 'deactivateTechnician',
          ),
        ),
        content: Text(
          strings.t(
            activating
                ? 'reactivateTechnicianMessage'
                : 'deactivateTechnicianMessage',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.t('confirm')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final previousActive = widget.technician.isActive;
    final previousAvailable = widget.technician.isAvailable;
    widget.technician
      ..isActive = activating
      ..isAvailable = activating;
    try {
      await widget.technicianRepository.updateTechnician(widget.technician);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).t('changesSaved'))),
      );
    } on TechnicianRepositoryException catch (error) {
      widget.technician
        ..isActive = previousActive
        ..isAvailable = previousAvailable;
      if (mounted) _showError(error.message);
    }
  }

  Future<void> _assignReport() async {
    final strings = AppLocalizations.of(context);
    final choices = widget.reports
        .where(
          (report) =>
              report.assignedTechnicianId == null &&
              report.status != 'Resolved' &&
              report.status != 'Rejected',
        )
        .toList();
    if (choices.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(strings.t('noUnassignedReports'))));
      return;
    }
    final selected = await showModalBottomSheet<MaintenanceReport>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          children: [
            Text(
              strings.t('assignReport'),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            for (final report in choices)
              ListTile(
                title: Text(report.title),
                subtitle: Text('${report.id} · ${report.location}'),
                trailing: Text(strings.dataLabel(report.priority)),
                onTap: () => Navigator.pop(sheetContext, report),
              ),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    try {
      final updated = await widget.reportRepository.updateReport(
        report: selected,
        status: selected.status,
        priority: selected.priority,
        category: selected.category,
        location: selected.location,
        isEscalated: selected.isEscalated,
        assignedTechnicianId: widget.technician.id,
        dueAt: selected.dueAt,
        changeNote: strings.t('assignedFromTeamPage', {
          'name': widget.technician.name,
        }),
      );
      updated.assignedTechnician = widget.technician.assignmentLabel;
      final index = widget.reports.indexWhere(
        (report) => report.databaseId == updated.databaseId,
      );
      if (index != -1) widget.reports[index] = updated;
      if (mounted) setState(() {});
    } on ReportRepositoryException catch (error) {
      if (mounted) _showError(error.message);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                tooltip: strings.back,
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                padding: const EdgeInsets.all(12),
                style: IconButton.styleFrom(
                  side: BorderSide(color: colors.outline, width: 1.2),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Center(
              child: CircleAvatar(
                radius: 42,
                backgroundColor: colors.primaryContainer,
                child: const Icon(Icons.person_outline_rounded, size: 40),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              widget.technician.name,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text(
              widget.technician.institutionalId,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                children: [
                  _TechnicianSettingRow(
                    icon: Icons.work_outline_rounded,
                    title: strings.t('availableAssignment'),
                    trailing: Switch(
                      value: widget.technician.isAvailable,
                      onChanged: widget.technician.isActive
                          ? _setAvailability
                          : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _TechnicianSettingRow(
                    icon: Icons.build_outlined,
                    title: strings.t('specialty'),
                    subtitle: strings.dataLabel(widget.technician.specialty),
                    trailing: IconButton(
                      onPressed: _editTechnician,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ),
                  if (widget.technician.phone.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _TechnicianSettingRow(
                      icon: Icons.phone_outlined,
                      title: strings.t('phoneNumber'),
                      subtitle: widget.technician.phone,
                      trailing: const SizedBox(width: 48),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              key: const Key('assign-report-from-team'),
              onPressed:
                  widget.technician.isActive && widget.technician.isAvailable
                  ? _assignReport
                  : null,
              icon: const Icon(Icons.assignment_add),
              label: Text(strings.t('assignReport')),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('toggle-technician-active'),
              onPressed: _toggleActive,
              icon: Icon(
                widget.technician.isActive
                    ? Icons.person_off_outlined
                    : Icons.person_add_alt_1_outlined,
              ),
              label: Text(
                strings.t(
                  widget.technician.isActive
                      ? 'deactivateTechnician'
                      : 'reactivateTechnician',
                ),
              ),
            ),
            const SizedBox(height: 26),
            Text(
              strings.t('activeAssignments'),
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            if (_active.isEmpty)
              Text(strings.t('noActiveAssignment'))
            else
              for (final report in _active) _AssignmentTile(report: report),
            const SizedBox(height: 26),
            Text(
              strings.t('completedJobs'),
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            if (_completed.isEmpty)
              Text(strings.t('noCompletedJobs'))
            else
              for (final report in _completed) _AssignmentTile(report: report),
          ],
        ),
      ),
    );
  }
}

class _TechnicianSettingRow extends StatelessWidget {
  const _TechnicianSettingRow({
    required this.icon,
    required this.title,
    required this.trailing,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Icon(icon, color: colors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
            ],
          ),
        ),
        trailing,
      ],
    );
  }
}

class _TechnicianFormValue {
  const _TechnicianFormValue({
    required this.staffId,
    required this.name,
    required this.phone,
    required this.specialty,
  });

  final String staffId;
  final String name;
  final String phone;
  final String specialty;
}

class _TechnicianFormSheet extends StatefulWidget {
  const _TechnicianFormSheet({this.technician});

  final Technician? technician;

  @override
  State<_TechnicianFormSheet> createState() => _TechnicianFormSheetState();
}

class _TechnicianFormSheetState extends State<_TechnicianFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _staffIdController;
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _specialtyController;

  @override
  void initState() {
    super.initState();
    _staffIdController = TextEditingController(
      text: widget.technician?.institutionalId,
    );
    _nameController = TextEditingController(text: widget.technician?.name);
    _phoneController = TextEditingController(text: widget.technician?.phone);
    _specialtyController = TextEditingController(
      text: widget.technician?.specialty ?? 'General',
    );
  }

  @override
  void dispose() {
    _staffIdController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _specialtyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Material(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        strings.t(
                          widget.technician == null
                              ? 'addTechnician'
                              : 'editTechnicianDetails',
                        ),
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      tooltip: strings.cancel,
                      icon: const Icon(Icons.close_rounded, size: 20),
                      style: IconButton.styleFrom(
                        backgroundColor: colors.surfaceContainerHighest,
                        foregroundColor: colors.onSurfaceVariant,
                        minimumSize: const Size.square(36),
                        maximumSize: const Size.square(36),
                        padding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                TextFormField(
                  key: const Key('technician-staff-id-field'),
                  controller: _staffIdController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(labelText: strings.t('staffId')),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? strings.t('fieldRequired')
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('technician-name-field'),
                  controller: _nameController,
                  decoration: InputDecoration(labelText: strings.t('fullName')),
                  validator: (value) => value == null || value.trim().length < 2
                      ? strings.t('fieldRequired')
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('technician-phone-field'),
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: strings.t('phoneNumber'),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('technician-specialty-field'),
                  controller: _specialtyController,
                  decoration: InputDecoration(
                    labelText: strings.t('specialty'),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? strings.t('fieldRequired')
                      : null,
                ),
                const SizedBox(height: 22),
                ElevatedButton(
                  onPressed: () {
                    if (!_formKey.currentState!.validate()) return;
                    Navigator.pop(
                      context,
                      _TechnicianFormValue(
                        staffId: _staffIdController.text.trim().toUpperCase(),
                        name: _nameController.text.trim(),
                        phone: _phoneController.text.trim(),
                        specialty: _specialtyController.text.trim(),
                      ),
                    );
                  },
                  child: Text(strings.t('save')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AssignmentTile extends StatelessWidget {
  const _AssignmentTile({required this.report});

  final MaintenanceReport report;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final dueAt = report.dueAt;
    final isOverdue =
        report.isOpen && dueAt != null && dueAt.isBefore(DateTime.now());
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.primaryContainer,
            ),
            child: Icon(Icons.handyman_outlined, color: colors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  report.title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${report.id} · ${report.location}',
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
                if (report.isOpen && dueAt != null)
                  Text(
                    '${strings.t('dueDate')} · '
                        '${MaterialLocalizations.of(context).formatShortDate(dueAt)}',
                    style: TextStyle(
                      color: isOverdue ? colors.error : colors.onSurfaceVariant,
                    ),
                  ),
                if (isOverdue)
                  Text(
                    strings.dataLabel('Overdue'),
                    style: TextStyle(color: colors.error),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              strings.dataLabel(report.status),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
