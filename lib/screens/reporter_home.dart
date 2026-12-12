import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import '../models/maintenance_report.dart';
import '../services/reports/report_repository.dart';
import '../services/reports/report_draft_store.dart';
import '../services/reports/report_history_store.dart';
import '../services/rewards/rewards_repository.dart';
import '../widgets/navigation/floating_dashboard_chrome.dart';
import '../widgets/profile/profile_avatar.dart';
import '../widgets/reports/report_evidence_image.dart';
import 'create_report.dart';
import 'inbox_screen.dart';
import 'profile_screen.dart';
import 'report_status.dart';
import 'rewards_screen.dart';
import 'reporting_status_screen.dart';

class ReporterHomeScreen extends StatefulWidget {
  const ReporterHomeScreen({
    required this.reportRepository,
    required this.user,
    required this.rewardsRepository,
    required this.onLogout,
    this.reportDraftStore,
    this.reportHistoryStore,
    super.key,
  });

  final ReportRepository reportRepository;
  final AppUser user;
  final RewardsRepository rewardsRepository;
  final VoidCallback onLogout;
  final ReportDraftStore? reportDraftStore;
  final ReportHistoryStore? reportHistoryStore;

  @override
  State<ReporterHomeScreen> createState() => _ReporterHomeScreenState();
}

class _ReporterHomeScreenState extends State<ReporterHomeScreen> {
  String _filter = 'Open';
  String _search = '';
  Timer? _searchDelay;
  final _reports = <MaintenanceReport>[];
  int? _nextCursor;
  bool _loadError = false;
  int _selectedTab = 0;
  int _unreadCount = 0;
  int _inboxVersion = 0;
  bool _isRefreshing = false;
  bool _checkingReportingStatus = false;
  int _reportsVersion = 0;
  bool _offline = false;
  DateTime? _lastRefreshedAt;

  ReportQuery get _query =>
      ReportQuery(status: _filter == 'All' ? null : _filter, search: _search);

  @override
  void initState() {
    super.initState();
    _refreshReports();
    _loadUnreadCount();
  }

  @override
  void dispose() {
    _searchDelay?.cancel();
    super.dispose();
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
    } on Exception {
      // The reports dashboard remains usable if notification loading fails.
    }
  }

  Future<void> _createReport() async {
    if (_checkingReportingStatus) return;
    setState(() => _checkingReportingStatus = true);
    DateTime? suspendedUntil;
    try {
      final status = await widget.reportRepository.fetchReportingStatus(
        widget.user,
      );
      suspendedUntil = status.suspendedUntil;
    } on ReportRepositoryException {
      // The form can still open offline for drafting. The server checks submission.
    } finally {
      if (mounted) setState(() => _checkingReportingStatus = false);
    }
    if (!mounted) return;
    if (suspendedUntil != null && suspendedUntil.isAfter(DateTime.now())) {
      final strings = AppLocalizations.of(context);
      final message = strings.t('reportingPausedUntil', {
        'date': formatReportingDate(context, suspendedUntil),
      });
      final openStatus = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(strings.t('suspensionStarted')),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(strings.close),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(strings.t('reportingStatus')),
            ),
          ],
        ),
      );
      if (openStatus == true && mounted) {
        openReportingStatus(context, widget.user, widget.reportRepository);
      }
      return;
    }
    final report = await Navigator.push<MaintenanceReport>(
      context,
      MaterialPageRoute(
        builder: (context) => CreateReportScreen(
          reporter: widget.user,
          reportRepository: widget.reportRepository,
          draftStore: widget.reportDraftStore,
        ),
      ),
    );
    if (report == null || !mounted) return;
    try {
      await widget.reportHistoryStore?.save(widget.user.id, report);
    } on Exception {
      // The cloud submission is already confirmed.
    }
    if (!mounted) return;
    _refreshReports();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).t('reportAdded'))),
    );
  }

  Future<void> _openReport(MaintenanceReport report, {bool? offline}) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => ReportStatusScreen(
          report: report,
          reporter: widget.user,
          reportRepository: widget.reportRepository,
          offline: offline ?? _offline,
        ),
      ),
    );
    if (!mounted) return;
    await _refreshReports();
  }

  Future<void> _refreshReports({bool more = false}) async {
    _searchDelay?.cancel();
    final cursor = more ? _nextCursor : null;
    if (more && (_isRefreshing || cursor == null)) return;
    final version = ++_reportsVersion;
    final query = _query;
    setState(() {
      _isRefreshing = true;
      _loadError = false;
      if (!more) _nextCursor = null;
    });
    try {
      final page = await widget.reportRepository.fetchReportPage(
        widget.user,
        query,
        before: cursor,
      );
      if (!mounted || version != _reportsVersion) return;
      setState(() {
        if (!more) _reports.clear();
        _reports.addAll(page.reports);
        _nextCursor = page.nextCursor;
        _offline = false;
      });
      try {
        final time = await widget.reportHistoryStore?.replace(
          widget.user.id,
          page.reports,
          merge:
              more ||
              query.status != null ||
              query.search.trim().isNotEmpty ||
              page.nextCursor != null,
        );
        if (mounted && version == _reportsVersion && time != null) {
          setState(() => _lastRefreshedAt = time);
        }
      } on Exception {
        // The fetched page is still available in memory.
      }
    } on ReportConnectionException {
      ReportHistorySnapshot? cached;
      try {
        cached = await widget.reportHistoryStore?.load(widget.user.id);
      } on Exception {
        // Keep any already loaded reports if the cache fails.
      }
      if (!mounted || version != _reportsVersion) return;
      setState(() {
        _offline = true;
        _nextCursor = null;
        if (cached != null && cached.reports.isNotEmpty) {
          _reports
            ..clear()
            ..addAll(cached.reports);
          _lastRefreshedAt = cached.lastRefreshedAt;
        }
      });
    } on ReportRepositoryException {
      if (mounted && version == _reportsVersion) {
        setState(() => _loadError = true);
      }
    } finally {
      if (mounted && version == _reportsVersion) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  void _setFilter(String filter) {
    if (filter == _filter) return;
    setState(() {
      _filter = filter;
      if (!_offline) _reports.clear();
      _nextCursor = null;
    });
    _refreshReports();
  }

  void _searchChanged(String value) {
    _searchDelay?.cancel();
    _reportsVersion++;
    setState(() {
      _search = value;
      if (!_offline) _reports.clear();
      _nextCursor = null;
      _isRefreshing = true;
      _loadError = false;
    });
    _searchDelay = Timer(const Duration(milliseconds: 300), _refreshReports);
  }

  void _openProfile() {
    setState(() => _selectedTab = 3);
  }

  void _selectTab(int index) {
    setState(() {
      _selectedTab = index;
      if (index == 1) _inboxVersion++;
    });
    _loadUnreadCount();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final lastRefresh = _lastRefreshedAt?.toLocal();
    final materialStrings = MaterialLocalizations.of(context);
    final displayedReports = _reports.where(_query.matches);

    return FloatingNavigationShell(
      navigationBar: _ReportsNavigation(
        selectedIndex: _selectedTab,
        unreadCount: _unreadCount,
        onSelected: _selectTab,
      ),
      body: IndexedStack(
        index: _selectedTab,
        children: [
          SafeArea(
            bottom: false,
            child: Stack(
              children: [
                RefreshIndicator(
                  onRefresh: _refreshReports,
                  displacement: FloatingDashboardTopBar.height + 16,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      20,
                      FloatingDashboardTopBar.height + 12,
                      20,
                      FloatingBottomBarFrame.bodyBottomPadding(context),
                    ),
                    children: [
                      Text(
                        strings.t('myReports'),
                        style: Theme.of(context).textTheme.displaySmall,
                      ),
                      const SizedBox(height: 24),
                      if (_offline) ...[
                        Text(strings.t('reportHistoryOffline')),
                        if (lastRefresh != null)
                          Text(
                            strings.t('reportHistoryLastRefresh', {
                              'date': materialStrings.formatMediumDate(
                                lastRefresh,
                              ),
                              'time': materialStrings.formatTimeOfDay(
                                TimeOfDay.fromDateTime(lastRefresh),
                                alwaysUse24HourFormat:
                                    MediaQuery.alwaysUse24HourFormatOf(context),
                              ),
                            }),
                          ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: _refreshReports,
                            child: Text(strings.t('retry')),
                          ),
                        ),
                      ],
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final filter in const [
                            'All',
                            'Open',
                            'Resolved',
                            'Rejected',
                          ])
                            ChoiceChip(
                              label: Text(strings.dataLabel(filter)),
                              selected: _filter == filter,
                              showCheckmark: false,
                              onSelected: (_) => _setFilter(filter),
                              labelStyle: TextStyle(
                                color: _filter == filter
                                    ? colors.onSecondary
                                    : colors.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                              selectedColor: colors.secondary,
                              backgroundColor: colors.primaryContainer,
                              side: BorderSide.none,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        key: const Key('reporter-report-search'),
                        onChanged: _searchChanged,
                        decoration: InputDecoration(
                          hintText: strings.t('search'),
                          prefixIcon: const Icon(Icons.search_rounded),
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (_isRefreshing) const LinearProgressIndicator(),
                      if (_loadError)
                        TextButton(
                          onPressed: () =>
                              _refreshReports(more: _nextCursor != null),
                          child: Text(strings.t('retry')),
                        ),
                      if (displayedReports.isEmpty &&
                          !_isRefreshing &&
                          !_loadError)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Text(
                            strings.t(
                              _offline && _reports.isEmpty
                                  ? 'noCachedReports'
                                  : 'noReportsFilter',
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      for (final report in displayedReports) ...[
                        _ReportCard(
                          report: report,
                          reportRepository: widget.reportRepository,
                          offline: _offline,
                          onTap: () => _openReport(report),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (_nextCursor != null && !_loadError)
                        OutlinedButton(
                          onPressed: _isRefreshing
                              ? null
                              : () => _refreshReports(more: true),
                          child: Text(strings.t('loadMoreReports')),
                        ),
                    ],
                  ),
                ),
                FloatingDashboardTopBar(
                  child: Row(
                    children: [
                      Tooltip(
                        message: strings.t('openProfile'),
                        child: InkWell(
                          onTap: _openProfile,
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
                        onPressed: _checkingReportingStatus
                            ? null
                            : _createReport,
                        icon: const Icon(Icons.add_rounded, size: 26),
                        label: Text(strings.t('newReport')),
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(166, 52),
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
          ),
          InboxScreen(
            key: ValueKey('reporter-inbox-$_inboxVersion'),
            user: widget.user,
            reportRepository: widget.reportRepository,
            embedded: true,
            onOpenReport: (report) => _openReport(report, offline: false),
            onUnreadChanged: (count) {
              if (mounted && count != _unreadCount) {
                setState(() => _unreadCount = count);
              }
            },
          ),
          RewardsScreen(
            user: widget.user,
            rewardsRepository: widget.rewardsRepository,
            embedded: true,
          ),
          ProfileScreen(
            user: widget.user,
            onLogout: widget.onLogout,
            reportRepository: widget.reportRepository,
            rewardsRepository: widget.rewardsRepository,
            unreadCount: _unreadCount,
            embedded: true,
            onOpenInbox: () => _selectTab(1),
            onOpenRewards: () => _selectTab(2),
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
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.report,
    required this.reportRepository,
    required this.onTap,
    required this.offline,
  });

  final MaintenanceReport report;
  final ReportRepository reportRepository;
  final VoidCallback onTap;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final resolved = report.status == 'Resolved';
    final rejected = report.status == 'Rejected';
    return Material(
      key: Key('reporter-report-card-${report.id}'),
      color: rejected
          ? colors.errorContainer.withValues(alpha: 0.55)
          : resolved
          ? colors.secondaryContainer.withValues(alpha: 0.55)
          : colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                padding: const EdgeInsets.all(1.2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.outline, width: 1.2),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ReportEvidenceImage(
                      key: Key('reporter-report-thumbnail-${report.id}'),
                      evidencePath: offline ? null : report.evidencePath,
                      reportRepository: reportRepository,
                      width: 47.6,
                      height: 47.6,
                      borderRadius: 24,
                      placeholderIcon: rejected
                          ? Icons.block_rounded
                          : resolved
                          ? Icons.check_rounded
                          : Icons.build_outlined,
                    ),
                    if (resolved || rejected)
                      Positioned(
                        right: -4,
                        bottom: -4,
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: rejected ? colors.error : colors.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: colors.surface, width: 2),
                          ),
                          child: Icon(
                            rejected
                                ? Icons.close_rounded
                                : Icons.check_rounded,
                            color: rejected ? colors.onError : colors.onPrimary,
                            size: 14,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(report.id),
                    Text(report.location),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _ReportPill(
                          label: strings.dataLabel(report.status),
                          status: report.status,
                        ),
                        _ReportPill(label: strings.dataLabel(report.priority)),
                        if (report.strikeIssued)
                          _ReportPill(
                            label: strings.t('strikeIssued'),
                            status: report.status,
                          ),
                      ],
                    ),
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
        ),
      ),
    );
  }
}

class _ReportPill extends StatelessWidget {
  const _ReportPill({required this.label, this.status});

  final String label;
  final String? status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final background = switch (status) {
      'Rejected' => colors.errorContainer,
      'Resolved' => colors.secondary,
      null => colors.surface,
      _ => colors.primaryContainer,
    };
    final foreground = switch (status) {
      'Rejected' => colors.onErrorContainer,
      'Resolved' => colors.onSecondary,
      _ => colors.onPrimaryContainer,
    };
    final icon = switch (status) {
      'Rejected' => Icons.block_rounded,
      'Resolved' => Icons.check_circle_rounded,
      null => null,
      _ => Icons.schedule_rounded,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: foreground),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: status == null ? colors.onSurface : foreground,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportsNavigation extends StatelessWidget {
  const _ReportsNavigation({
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
                key: const Key('bottom-nav-highlight'),
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(32),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: _NavItem(
                    key: const Key('bottom-nav-reports'),
                    icon: Icons.home_outlined,
                    label: strings.t('reports'),
                    onTap: () => onSelected(0),
                  ),
                ),
                Expanded(
                  child: _NavItem(
                    key: const Key('bottom-nav-inbox'),
                    icon: Icons.notifications_none_rounded,
                    label: strings.t('inbox'),
                    badgeCount: unreadCount,
                    onTap: () => onSelected(1),
                  ),
                ),
                Expanded(
                  child: _NavItem(
                    key: const Key('bottom-nav-rewards'),
                    icon: Icons.emoji_events_outlined,
                    label: strings.t('rewards'),
                    onTap: () => onSelected(2),
                  ),
                ),
                Expanded(
                  child: _NavItem(
                    key: const Key('bottom-nav-profile'),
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

class _NavItem extends StatelessWidget {
  const _NavItem({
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
