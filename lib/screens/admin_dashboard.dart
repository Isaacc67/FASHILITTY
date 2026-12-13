import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import '../models/maintenance_report.dart';
import '../models/technician.dart';
import '../services/reports/report_history_store.dart';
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
    required this.reportRepository,
    required this.technicianRepository,
    required this.user,
    required this.onLogout,
    this.historyStore,
    super.key,
  });

  final ReportRepository reportRepository;
  final TechnicianRepository technicianRepository;
  final AppUser user;
  final VoidCallback onLogout;
  final ReportHistoryStore? historyStore;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _searchController = TextEditingController();
  final List<Technician> _technicians = [];
  String? _statusFilter = 'Open';
  final _reports = <MaintenanceReport>[];
  final _teamReports = <MaintenanceReport>[];
  ReportSummary? _summary;
  bool _summaryError = false;
  bool _teamLoading = false;
  bool _teamLoaded = false;
  bool _pageLoading = false;
  bool _pageError = false;
  ReportHistorySnapshot? _cachedPage;
  Future<void>? _cacheSync;
  int? _nextCursor;
  int _pageRequest = 0;
  int _summaryRequest = 0;
  Timer? _searchDelay;
  String? _priorityFilter;
  String? _categoryFilter;
  String? _technicianFilter;
  bool _escalatedOnly = false;
  String _search = '';
  int _selectedTab = 0;
  bool _techniciansLoading = false;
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
    _loadPage();
    _cacheLatestReports();
    _loadSummary();
    _loadTechnicians();
    _loadUnreadCount();
  }

  @override
  void dispose() {
    _searchDelay?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadTechnicians() async {
    if (_techniciansLoading) return;
    setState(() {
      _techniciansLoading = true;
      _techniciansError = null;
    });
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
    if (index == 1) _loadTeamReports();
    if (index == 0 && _selectedTab == 1) {
      _loadPage();
      _loadSummary();
    }
    setState(() {
      _selectedTab = index;
      if (index == 2) _inboxVersion++;
    });
    _loadUnreadCount();
  }

  Future<void> _openReport(MaintenanceReport report) async {
    await Navigator.push<MaintenanceReport>(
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
    await Future.wait([_loadPage(), _loadSummary(), _cacheLatestReports()]);
  }

  Future<void> _cacheLatestReports() async {
    final store = widget.historyStore;
    if (store == null) return;
    final inProgress = _cacheSync;
    if (inProgress != null) {
      await inProgress;
      if (!mounted) return;
    }
    final sync = _saveLatestReports(store);
    _cacheSync = sync;
    try {
      await sync;
    } finally {
      if (_cacheSync == sync) _cacheSync = null;
    }
  }

  Future<void> _saveLatestReports(ReportHistoryStore store) async {
    final admin = widget.user;
    try {
      final latest = await widget.reportRepository.fetchReportPage(
        admin,
        const ReportQuery(status: null),
      );
      if (mounted) await store.replace(admin.id, latest.reports);
    } on Exception {
      // The live dashboard and the previous snapshot remain available.
    }
  }

  Future<void> _loadTeamReports() async {
    if (_teamLoading) return;
    setState(() => _teamLoading = true);
    try {
      final reports = await widget.reportRepository.fetchReports(widget.user);
      if (!mounted) return;
      setState(() {
        _teamReports
          ..clear()
          ..addAll(reports);
        _teamLoaded = true;
      });
    } on ReportRepositoryException {
      if (mounted) setState(() => _teamLoaded = false);
    } finally {
      if (mounted) setState(() => _teamLoading = false);
    }
  }

  Future<void> _showFilters() async {
    final strings = AppLocalizations.of(context);
    var status = _statusFilter;
    var priority = _priorityFilter;
    var category = _categoryFilter;
    var technician = _technicianFilter;
    var escalatedOnly = _escalatedOnly;
    final categories = _summary?.categories ?? const <String>[];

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
                            'Open',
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
      _loadPage();
    }
  }

  Future<void> _loadPage({bool more = false}) async {
    _searchDelay?.cancel();
    final cursor = more ? _nextCursor : null;
    if (more && (_pageLoading || cursor == null)) return;
    final query = ReportQuery(
      status: _statusFilter,
      search: _search,
      priority: _priorityFilter,
      category: _categoryFilter,
      technician: _technicianFilter,
      escalatedOnly: _escalatedOnly,
    );
    final request = ++_pageRequest;
    setState(() {
      _pageLoading = true;
      _pageError = false;
      if (!more) {
        _reports.clear();
        _nextCursor = null;
      }
    });
    try {
      final page = await widget.reportRepository.fetchReportPage(
        widget.user,
        query,
        before: cursor,
      );
      if (!mounted || request != _pageRequest) return;
      setState(() {
        _cachedPage = null;
        _reports.addAll(page.reports);
        _nextCursor = page.nextCursor;
      });
    } on ReportConnectionException {
      if (more && mounted && request == _pageRequest) {
        setState(() => _pageError = true);
      } else {
        await _showSavedPage(query, request);
      }
    } on ReportRepositoryException {
      if (mounted && request == _pageRequest) {
        setState(() {
          _cachedPage = null;
          _pageError = true;
        });
      }
    } finally {
      if (mounted && request == _pageRequest) {
        setState(() => _pageLoading = false);
      }
    }
  }

  Future<void> _showSavedPage(ReportQuery query, int request) async {
    if (!mounted || request != _pageRequest) return;
    ReportHistorySnapshot? snapshot;
    try {
      snapshot = await widget.historyStore?.load(widget.user.id);
    } on Exception {
      // An unreadable cache is treated as no saved reports.
    }
    if (!mounted || request != _pageRequest) return;
    setState(() {
      _cachedPage = snapshot?.lastRefreshedAt == null ? null : snapshot;
      _pageError = _cachedPage == null;
      if (_cachedPage case final saved?) {
        _reports
          ..clear()
          ..addAll(saved.reports.where(query.matches));
      }
    });
  }

  Future<void> _refreshDashboard() async {
    await Future.wait([_loadPage(), _loadSummary(), _cacheLatestReports()]);
  }

  Future<void> _loadSummary() async {
    final request = ++_summaryRequest;
    try {
      final summary = await widget.reportRepository.fetchReportSummary(
        widget.user,
      );
      if (mounted && request == _summaryRequest) {
        setState(() {
          _summary = summary;
          _summaryError = false;
        });
      }
    } on ReportRepositoryException {
      if (mounted && request == _summaryRequest) {
        setState(() => _summaryError = true);
      }
    }
  }

  void _searchChanged(String value) {
    _search = value;
    _searchDelay?.cancel();
    _pageRequest++;
    setState(() {
      _reports.clear();
      _nextCursor = null;
      _pageLoading = true;
      _pageError = false;
    });
    _searchDelay = Timer(const Duration(milliseconds: 300), _loadPage);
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
          if (_techniciansLoading)
            const Center(child: CircularProgressIndicator())
          else if (_techniciansError case final String error)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(error, textAlign: TextAlign.center),
                    TextButton(
                      onPressed: _loadTechnicians,
                      child: Text(strings.t('retry')),
                    ),
                  ],
                ),
              ),
            )
          else if (!_teamLoaded)
            Center(
              child: _selectedTab != 1
                  ? const SizedBox.shrink()
                  : _teamLoading
                  ? const CircularProgressIndicator()
                  : TextButton(
                      onPressed: _loadTeamReports,
                      child: Text(strings.t('retry')),
                    ),
            )
          else
            TechnicianManagementScreen(
              technicians: _technicians,
              technicianRepository: widget.technicianRepository,
              reportRepository: widget.reportRepository,
              reports: _teamReports,
              embedded: true,
            ),
          InboxScreen(
            key: ValueKey('admin-inbox-$_inboxVersion'),
            user: widget.user,
            reportRepository: widget.reportRepository,
            embedded: true,
            onOpenReport: _openReport,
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
    final summary = _summary;
    final savedAt = _cachedPage?.lastRefreshedAt;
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
                  _StatCard(value: summary?.open, label: strings.t('open')),
                  const SizedBox(width: 8),
                  _StatCard(
                    value: summary?.resolved,
                    label: strings.dataLabel('Resolved'),
                  ),
                  const SizedBox(width: 8),
                  _StatCard(value: summary?.total, label: strings.t('total')),
                ],
              ),
              if (_techniciansLoading) ...[
                const SizedBox(height: 10),
                const LinearProgressIndicator(),
              ],
              if (_techniciansError != null) ...[
                const SizedBox(height: 10),
                Text(_techniciansError!, style: TextStyle(color: colors.error)),
                TextButton(
                  onPressed: _loadTechnicians,
                  child: Text(strings.t('retry')),
                ),
              ],
              if (_summaryError)
                TextButton(
                  onPressed: _loadSummary,
                  child: Text(strings.t('reportSummaryRetry')),
                ),
              if (summary != null && summary.escalated > 0) ...[
                const SizedBox(height: 18),
                Material(
                  key: const Key('escalated-reports-banner'),
                  color: colors.errorContainer,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    onTap: () {
                      _searchController.clear();
                      setState(() {
                        _escalatedOnly = true;
                        _statusFilter = 'Open';
                        _priorityFilter = null;
                        _categoryFilter = null;
                        _technicianFilter = null;
                        _search = '';
                      });
                      _loadPage();
                    },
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
                                    'count': summary.escalated,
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
                key: const Key('admin-report-search'),
                controller: _searchController,
                onChanged: _searchChanged,
                decoration: InputDecoration(
                  hintText: strings.t('search'),
                  prefixIcon: _search.isEmpty
                      ? const Icon(Icons.search_rounded)
                      : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchController.clear();
                      _searchChanged('');
                    },
                  ),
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
              if (_pageLoading) const LinearProgressIndicator(),
              if (savedAt != null) ...[
                Text(strings.t('adminSavedReports')),
                Text(
                  strings.t('reportHistoryLastRefresh', {
                    'date': MaterialLocalizations.of(context)
                        .formatShortDate(savedAt),
                    'time': MaterialLocalizations.of(context)
                        .formatTimeOfDay(TimeOfDay.fromDateTime(savedAt)),
                  }),
                ),
                TextButton(
                  onPressed: _pageLoading ? null : _refreshDashboard,
                  child: Text(strings.t('retry')),
                ),
              ],
              if (_pageError)
                TextButton(
                  onPressed: _nextCursor != null
                      ? () => _loadPage(more: true)
                      : _refreshDashboard,
                  child: Text(strings.t('retry')),
                ),
              if (_reports.isEmpty && !_pageLoading && !_pageError)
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
              for (final report in _reports) ...[
                _AdminReportCard(
                  report: report,
                  reportRepository: widget.reportRepository,
                  onTap: savedAt == null ? () => _openReport(report) : null,
                ),
                const SizedBox(height: 14),
              ],
              if (_nextCursor != null && !_pageError)
                OutlinedButton(
                  onPressed: _pageLoading ? null : () => _loadPage(more: true),
                  child: Text(strings.t('loadMoreReports')),
                ),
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
                  onPressed: () => _selectTab(1),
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
                  labelStyle: TextStyle(
                    color: selected == option.key
                        ? colors.onSecondary
                        : colors.onSurface,
                  ),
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

  final int? value;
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
              value?.toString() ?? '—',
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
  final VoidCallback? onTap;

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
                      evidencePath: onTap == null ? null : report.evidencePath,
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
                  if (onTap != null)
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
