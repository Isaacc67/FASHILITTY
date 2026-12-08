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

class ReporterHomeScreen extends StatefulWidget {
  const ReporterHomeScreen({
    required this.reports,
    required this.reportRepository,
    required this.user,
    required this.rewardsRepository,
    required this.onLogout,
    this.reportDraftStore,
    this.reportHistoryStore,
    this.initiallyOffline = false,
    this.initialHistoryRefresh,
    super.key,
  });

  final List<MaintenanceReport> reports;
  final ReportRepository reportRepository;
  final AppUser user;
  final RewardsRepository rewardsRepository;
  final VoidCallback onLogout;
  final ReportDraftStore? reportDraftStore;
  final ReportHistoryStore? reportHistoryStore;
  final bool initiallyOffline;
  final DateTime? initialHistoryRefresh;

  @override
  State<ReporterHomeScreen> createState() => _ReporterHomeScreenState();
}

class _ReporterHomeScreenState extends State<ReporterHomeScreen> {
  String _filter = 'All';
  int _selectedTab = 0;
  int _unreadCount = 0;
  int _inboxVersion = 0;
  bool _isRefreshing = false;
  int _reportsVersion = 0;
  late bool _offline = widget.initiallyOffline;
  late DateTime? _lastRefreshedAt = widget.initialHistoryRefresh;

  @override
  void initState() {
    super.initState();
    _loadUnreadCount();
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
    setState(() {
      _reportsVersion++;
      widget.reports.removeWhere((item) => item.id == report.id);
      widget.reports.insert(0, report);
    });
    try {
      await widget.reportHistoryStore?.save(widget.user.id, report);
    } on Exception {
      // The cloud submission is already confirmed.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).t('reportAdded'))),
    );
  }

  Future<void> _openReport(MaintenanceReport report) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => ReportStatusScreen(
          report: report,
          reporter: widget.user,
          reportRepository: widget.reportRepository,
          offline: _offline,
        ),
      ),
    );
    if (!mounted) return;
    await _refreshReports();
  }

  Future<void> _refreshReports() async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    final version = _reportsVersion;
    try {
      final refreshed = await widget.reportRepository.fetchReports(widget.user);
      if (!mounted || version != _reportsVersion) return;
      setState(() {
        _offline = false;
        widget.reports
          ..clear()
          ..addAll(refreshed);
      });
      try {
        final refreshedAt = await widget.reportHistoryStore?.replace(
          widget.user.id,
          refreshed,
        );
        if (mounted && refreshedAt != null) {
          setState(() => _lastRefreshedAt = refreshedAt);
        }
      } on Exception {
        // Keep the fresh results visible if the device cache is unavailable.
      }
    } on ReportConnectionException {
      if (mounted) setState(() => _offline = true);
    } catch (_) {
      if (!mounted) return;
      final strings = AppLocalizations.of(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(strings.t('reportRefreshError'))),
        );
    } finally {
      _isRefreshing = false;
    }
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
    final displayedReports = widget.reports.where((report) {
      return switch (_filter) {
        'Open' => report.status != 'Resolved' && report.status != 'Rejected',
        'Resolved' => report.status == 'Resolved',
        'Rejected' => report.status == 'Rejected',
        _ => true,
      };
    }).toList();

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
                              onSelected: (_) =>
                                  setState(() => _filter = filter),
                              labelStyle: TextStyle(
                                color: colors.onPrimaryContainer,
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
                      const SizedBox(height: 18),
                      if (displayedReports.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Text(
                            strings.t(
                              _offline && widget.reports.isEmpty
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
                        onPressed: _createReport,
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
    final foreground = status == 'Rejected'
        ? colors.onErrorContainer
        : colors.onPrimaryContainer;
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
