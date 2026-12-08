import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import '../models/maintenance_report.dart';
import '../models/technician.dart';
import '../services/reports/report_repository.dart';
import '../services/users/technician_repository.dart';
import '../widgets/navigation/floating_dashboard_chrome.dart';
import '../widgets/profile/profile_avatar.dart';
import '../widgets/reports/report_evidence_image.dart';
import 'admin_report_detail.dart';
import 'inbox_screen.dart';
import 'profile_screen.dart';
import 'technician_management.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({
    required this.reports,
    required this.reportRepository,
    required this.technicianRepository,
    required this.user,
    required this.onLogout,
    super.key,
  });

  final List<MaintenanceReport> reports;
  final ReportRepository reportRepository;
  final TechnicianRepository technicianRepository;
  final AppUser user;
  final VoidCallback onLogout;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _searchController = TextEditingController();
  final List<Technician> _technicians = [];
  String? _statusFilter;
  String? _priorityFilter;
  String? _categoryFilter;
  String? _technicianFilter;
  bool _escalatedOnly = false;
  String _search = '';
  int _selectedTab = 0;
  bool _techniciansLoading = true;
  String? _techniciansError;
  int _unreadCount = 0;
  int _inboxVersion = 0;

  int get _activeFilterCount =>
      [
        _statusFilter,
        _priorityFilter,
        _categoryFilter,
        _technicianFilter,
      ].whereType<String>().length +
      (_escalatedOnly ? 1 : 0);

  @override
  void initState() {
    super.initState();
    _loadTechnicians();
    _loadUnreadCount();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

  Future<void> _loadUnreadCount() async {
    try {
      final notifications = await widget.reportRepository.fetchNotifications(
        widget.user,
      );
      if (mounted) {
        setState(() {
          _unreadCount = notifications.where((item) => !item.isRead).length;
        });
      }
    } on ReportRepositoryException {
      // Report management remains available if the inbox is unavailable.
    }
  }

  void _selectTab(int index) {
    setState(() {
      _selectedTab = index;
      if (index == 2) _inboxVersion++;
    });
    _loadUnreadCount();
  }

  Future<void> _openReport(MaintenanceReport report) async {
    final updated = await Navigator.push<MaintenanceReport>(
      context,
      MaterialPageRoute(
        builder: (context) => AdminReportDetailScreen(
          report: report,
          admin: widget.user,
          technicians: _technicians,
          reportRepository: widget.reportRepository,
        ),
      ),
    );
    if (!mounted) return;
    if (updated != null) {
      final index = widget.reports.indexWhere(
        (item) => item.databaseId == updated.databaseId,
      );
      if (index != -1) setState(() => widget.reports[index] = updated);
    }
    try {
      final refreshed = await widget.reportRepository.fetchReports(widget.user);
      if (!mounted) return;
      setState(() {
        widget.reports
          ..clear()
          ..addAll(refreshed);
      });
    } on ReportRepositoryException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _showFilters() async {
    final strings = AppLocalizations.of(context);
    var status = _statusFilter;
    var priority = _priorityFilter;
    var category = _categoryFilter;
    var technician = _technicianFilter;
    var escalatedOnly = _escalatedOnly;
    final categories =
        widget.reports.map((report) => report.category).toSet().toList()
          ..sort();

    final selected = await showModalBottomSheet<_AdminFilterSelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => FractionallySizedBox(
          heightFactor: 0.9,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings.t('filterReports'),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(strings.t('filterReportsHelp')),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView(
                    children: [
                      _FilterToggleSection(
                        title: strings.t('attention'),
                        label: strings.t('escalatedOnly'),
                        selected: escalatedOnly,
                        onSelected: (value) =>
                            setSheetState(() => escalatedOnly = value),
                      ),
                      _FilterChoiceSection(
                        title: strings.t('status'),
                        selected: status,
                        options: [
                          MapEntry(null, strings.dataLabel('All')),
                          for (final value in const [
                            'Submitted',
                            'Under Review',
                            'In Progress',
                            'Resolved',
                            'Rejected',
                          ])
                            MapEntry(value, strings.dataLabel(value)),
                        ],
                        onSelected: (value) =>
                            setSheetState(() => status = value),
                      ),
                      _FilterChoiceSection(
                        title: strings.t('priority'),
                        selected: priority,
                        options: [
                          MapEntry(null, strings.dataLabel('All')),
                          for (final value in const [
                            'Unassessed',
                            'Low',
                            'Medium',
                            'High',
                          ])
                            MapEntry(value, strings.dataLabel(value)),
                        ],
                        onSelected: (value) =>
                            setSheetState(() => priority = value),
                      ),
                      _FilterChoiceSection(
                        title: strings.t('category'),
                        selected: category,
                        options: [
                          MapEntry(null, strings.dataLabel('All')),
                          for (final value in categories)
                            MapEntry(value, strings.dataLabel(value)),
                        ],
                        onSelected: (value) =>
                            setSheetState(() => category = value),
                      ),
                      _FilterChoiceSection(
                        title: strings.t('assignedTechnician'),
                        selected: technician,
                        options: [
                          MapEntry(null, strings.dataLabel('All')),
                          MapEntry(
                            'unassigned',
                            strings.dataLabel('Unassigned'),
                          ),
                          for (final value in _technicians)
                            MapEntry(value.id, value.assignmentLabel),
                        ],
                        onSelected: (value) =>
                            setSheetState(() => technician = value),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setSheetState(() {
                          status = null;
                          priority = null;
                          category = null;
                          technician = null;
                          escalatedOnly = false;
                        }),
                        child: Text(strings.t('clearFilters')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        key: const Key('apply-admin-filters'),
                        onPressed: () => Navigator.pop(
                          sheetContext,
                          _AdminFilterSelection(
                            status: status,
                            priority: priority,
                            category: category,
                            technician: technician,
                            escalatedOnly: escalatedOnly,
                          ),
                        ),
                        child: Text(strings.t('applyFilters')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (selected != null && mounted) {
      setState(() {
        _statusFilter = selected.status;
        _priorityFilter = selected.priority;
        _categoryFilter = selected.category;
        _technicianFilter = selected.technician;
        _escalatedOnly = selected.escalatedOnly;
      });
    }
  }

  List<MaintenanceReport> get _displayedReports {
    return widget.reports.where((report) {
      final matchesStatus =
          _statusFilter == null || report.status == _statusFilter;
      final matchesPriority =
          _priorityFilter == null || report.priority == _priorityFilter;
      final matchesCategory =
          _categoryFilter == null || report.category == _categoryFilter;
      final matchesTechnician =
          _technicianFilter == null ||
          (_technicianFilter == 'unassigned'
              ? report.assignedTechnicianId == null
              : report.assignedTechnicianId == _technicianFilter);
      final matchesEscalation = !_escalatedOnly || report.isEscalated;
      final query = _search.toLowerCase();
      final matchesSearch =
          query.isEmpty ||
          report.title.toLowerCase().contains(query) ||
          report.id.toLowerCase().contains(query) ||
          report.location.toLowerCase().contains(query);
      return matchesStatus &&
          matchesPriority &&
          matchesCategory &&
          matchesTechnician &&
          matchesEscalation &&
          matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return FloatingNavigationShell(
      navigationBar: _AdminNavigation(
        selectedIndex: _selectedTab,
        unreadCount: _unreadCount,
        onSelected: _selectTab,
      ),
      body: IndexedStack(
        index: _selectedTab,
        children: [
          _buildDashboard(strings, colors),
          TechnicianManagementScreen(
            technicians: _technicians,
            technicianRepository: widget.technicianRepository,
            reportRepository: widget.reportRepository,
            reports: widget.reports,
            embedded: true,
          ),
          InboxScreen(
            key: ValueKey('admin-inbox-$_inboxVersion'),
            user: widget.user,
            reportRepository: widget.reportRepository,
            embedded: true,
            onUnreadChanged: (count) {
              if (mounted && count != _unreadCount) {
                setState(() => _unreadCount = count);
              }
            },
          ),
          ProfileScreen(
            user: widget.user,
            onLogout: widget.onLogout,
            reportRepository: widget.reportRepository,
            unreadCount: _unreadCount,
            embedded: true,
            onOpenInbox: () => _selectTab(2),
            onUnreadChanged: (count) {
              if (mounted && count != _unreadCount) {
                setState(() => _unreadCount = count);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDashboard(AppLocalizations strings, ColorScheme colors) {
    final openCount = widget.reports
        .where(
          (report) =>
              report.status != 'Resolved' && report.status != 'Rejected',
        )
        .length;
    final resolvedCount = widget.reports
        .where((report) => report.status == 'Resolved')
        .length;
    final escalatedCount = widget.reports
        .where(
          (report) =>
              report.isEscalated &&
              report.status != 'Resolved' &&
              report.status != 'Rejected',
        )
        .length;
    final reports = _displayedReports;
    return SafeArea(
      bottom: false,
      child: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(
              20,
              FloatingDashboardTopBar.height + 12,
              20,
              FloatingBottomBarFrame.bodyBottomPadding(context),
            ),
            children: [
              Text(
                strings.t('dashboard'),
                style: Theme.of(context).textTheme.displaySmall,
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  _StatCard(value: openCount, label: strings.t('open')),
                  const SizedBox(width: 8),
                  _StatCard(
                    value: resolvedCount,
                    label: strings.dataLabel('Resolved'),
                  ),
                  const SizedBox(width: 8),
                  _StatCard(
                    value: widget.reports.length,
                    label: strings.t('total'),
                  ),
                ],
              ),
              if (_techniciansLoading) ...[
                const SizedBox(height: 10),
                const LinearProgressIndicator(),
              ],
              if (_techniciansError != null) ...[
                const SizedBox(height: 10),
                Text(_techniciansError!, style: TextStyle(color: colors.error)),
              ],
              if (escalatedCount > 0) ...[
                const SizedBox(height: 18),
                Material(
                  key: const Key('escalated-reports-banner'),
                  color: colors.errorContainer,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    onTap: () => setState(() => _escalatedOnly = true),
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(
                            Icons.priority_high_rounded,
                            color: colors.onErrorContainer,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strings.t('escalatedReportsCount', {
                                    'count': escalatedCount,
                                  }),
                                  style: TextStyle(
                                    color: colors.onErrorContainer,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  strings.t('escalatedReportsHelp'),
                                  style: TextStyle(
                                    color: colors.onErrorContainer,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: colors.onErrorContainer,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 26),
              Text(
                strings.t('maintenanceReports'),
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _search = value),
                decoration: InputDecoration(
                  hintText: strings.t('search'),
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: IconButton(
                    key: const Key('admin-report-filter'),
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
              if (reports.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Text(
                    strings.t('noReportsFilter'),
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final report in reports) ...[
                _AdminReportCard(
                  report: report,
                  reportRepository: widget.reportRepository,
                  onTap: () => _openReport(report),
                ),
                const SizedBox(height: 14),
              ],
            ],
          ),
          FloatingDashboardTopBar(
            child: Row(
              children: [
                Tooltip(
                  message: strings.t('openProfile'),
                  child: InkWell(
                    onTap: () => setState(() => _selectedTab = 3),
                    customBorder: const CircleBorder(),
                    child: ProfileAvatar(
                      fullName: widget.user.fullName,
                      avatarPath: widget.user.avatarPath,
                      radius: 28,
                    ),
                  ),
                ),
                const Spacer(),
                ElevatedButton.icon(
                  key: const Key('admin-technicians-button'),
                  onPressed: () => setState(() => _selectedTab = 1),
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(strings.t('technicians')),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(170, 52),
                    textStyle: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminFilterSelection {
  const _AdminFilterSelection({
    required this.status,
    required this.priority,
    required this.category,
    required this.technician,
    required this.escalatedOnly,
  });

  final String? status;
  final String? priority;
  final String? category;
  final String? technician;
  final bool escalatedOnly;
}

class _FilterToggleSection extends StatelessWidget {
  const _FilterToggleSection({
    required this.title,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String title;
  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 9),
          FilterChip(
            key: const Key('filter-escalated-only'),
            label: Text(label),
            selected: selected,
            showCheckmark: true,
            selectedColor: colors.errorContainer,
            onSelected: onSelected,
          ),
        ],
      ),
    );
  }
}

class _FilterChoiceSection extends StatelessWidget {
  const _FilterChoiceSection({
    required this.title,
    required this.selected,
    required this.options,
    required this.onSelected,
  });

  final String title;
  final String? selected;
  final List<MapEntry<String?, String>> options;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in options)
                ChoiceChip(
                  label: Text(option.value),
                  selected: selected == option.key,
                  showCheckmark: false,
                  selectedColor: colors.secondary,
                  backgroundColor: colors.surfaceContainerLow,
                  side: BorderSide(color: colors.outlineVariant),
                  onSelected: (_) => onSelected(option.key),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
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
            const SizedBox(height: 4),
            Text(label),
          ],
        ),
      ),
    );
  }
}

class _AdminReportCard extends StatelessWidget {
  const _AdminReportCard({
    required this.report,
    required this.reportRepository,
    required this.onTap,
  });

  final MaintenanceReport report;
  final ReportRepository reportRepository;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final isClosed = report.status == 'Resolved' || report.status == 'Rejected';
    return Material(
      key: Key('admin-report-card-${report.id}'),
      color: report.isEscalated
          ? colors.errorContainer.withValues(alpha: 0.55)
          : isClosed
          ? colors.surfaceContainerHigh
          : colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: report.isEscalated ? colors.error : Colors.transparent,
          width: report.isEscalated ? 1.5 : 0,
        ),
      ),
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
                  Container(
                    width: 50,
                    height: 50,
                    padding: const EdgeInsets.all(1.2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.outline),
                    ),
                    child: ReportEvidenceImage(
                      key: Key('admin-report-thumbnail-${report.id}'),
                      evidencePath: report.evidencePath,
                      reportRepository: reportRepository,
                      width: 47.6,
                      height: 47.6,
                      borderRadius: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          report.title,
                          style: TextStyle(
                            color: colors.onSurface,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text('${report.id} · ${report.location}'),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: colors.onSurfaceVariant,
                    size: 30,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (report.isEscalated)
                    _AdminPill(label: strings.t('escalated'), isAlert: true),
                  _AdminPill(label: strings.dataLabel(report.priority)),
                  _AdminPill(label: strings.dataLabel(report.status)),
                ],
              ),
              const SizedBox(height: 12),
              Text(strings.dataLabel(report.assignedTechnician)),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminPill extends StatelessWidget {
  const _AdminPill({required this.label, this.isAlert = false});

  final String label;
  final bool isAlert;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: isAlert ? colors.error : colors.primaryContainer,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: isAlert ? colors.onError : colors.onPrimaryContainer,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _AdminNavigation extends StatelessWidget {
  const _AdminNavigation({
    required this.selectedIndex,
    required this.unreadCount,
    required this.onSelected,
  });

  final int selectedIndex;
  final int unreadCount;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return FloatingBottomBarFrame(
      child: LayoutBuilder(
        builder: (context, constraints) => Stack(
          children: [
            AnimatedPositioned(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              left: selectedIndex * constraints.maxWidth / 4,
              top: 0,
              bottom: 0,
              width: constraints.maxWidth / 4,
              child: Container(
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(32),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: _AdminNavItem(
                    key: const Key('admin-bottom-nav-dashboard'),
                    icon: Icons.home_outlined,
                    label: strings.t('dashboard'),
                    onTap: () => onSelected(0),
                  ),
                ),
                Expanded(
                  child: _AdminNavItem(
                    key: const Key('admin-bottom-nav-technicians'),
                    icon: Icons.groups_outlined,
                    label: strings.t('technicians'),
                    onTap: () => onSelected(1),
                  ),
                ),
                Expanded(
                  child: _AdminNavItem(
                    key: const Key('admin-bottom-nav-inbox'),
                    icon: Icons.notifications_none_rounded,
                    label: strings.t('inbox'),
                    badgeCount: unreadCount,
                    onTap: () => onSelected(2),
                  ),
                ),
                Expanded(
                  child: _AdminNavItem(
                    key: const Key('admin-bottom-nav-profile'),
                    icon: Icons.person_outline_rounded,
                    label: strings.t('profile'),
                    onTap: () => onSelected(3),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminNavItem extends StatelessWidget {
  const _AdminNavItem({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Badge.count(
            count: badgeCount,
            isLabelVisible: badgeCount > 0,
            child: Icon(icon, color: colors.primary, size: 24),
          ),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(color: colors.onSurface, fontSize: 9)),
        ],
      ),
    );
  }
}
