import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_notification.dart';
import '../models/app_user.dart';
import '../models/maintenance_report.dart';
import '../services/reports/report_repository.dart';
import '../widgets/navigation/floating_dashboard_chrome.dart';
import 'reporting_status_screen.dart';
import 'report_status.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen({
    required this.user,
    required this.reportRepository,
    super.key,
    this.embedded = false,
    this.onUnreadChanged,
    this.onOpenReport,
  });

  final AppUser user;
  final ReportRepository reportRepository;
  final bool embedded;
  final ValueChanged<int>? onUnreadChanged;
  final Future<void> Function(MaintenanceReport)? onOpenReport;

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  final List<AppNotification> _notifications = [];
  final Set<String> _markingRead = {};
  bool _loading = true;
  bool _unreadOnly = false;
  AppNotification? _selectedNotification;
  String? _error;
  bool _openingReport = false;

  Future<void> _openReport(String id) async {
    if (_openingReport) return;
    setState(() => _openingReport = true);
    try {
      final report = await widget.reportRepository.fetchReport(widget.user, id);
      if (!mounted) return;
      if (report == null) {
        _showError(AppLocalizations.of(context).t('linkedReportUnavailable'));
        return;
      }
      final open = widget.onOpenReport;
      if (open != null) {
        await open(report);
      } else {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => ReportStatusScreen(
              report: report,
              reporter: widget.user,
              reportRepository: widget.reportRepository,
            ),
          ),
        );
      }
    } on ReportRepositoryException {
      if (mounted) {
        _showError(AppLocalizations.of(context).t('linkedReportError'));
      }
    } finally {
      if (mounted) setState(() => _openingReport = false);
    }
  }

  int get _unreadCount =>
      _notifications.where((notification) => !notification.isRead).length;

  List<AppNotification> get _displayedNotifications => _unreadOnly
      ? _notifications.where((notification) => !notification.isRead).toList()
      : _notifications;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    try {
      final notifications = await widget.reportRepository.fetchNotifications(
        widget.user,
      );
      if (!mounted) return;
      setState(() {
        _notifications
          ..clear()
          ..addAll(notifications);
        _loading = false;
        _error = null;
      });
      widget.onUnreadChanged?.call(_unreadCount);
    } on ReportConnectionException {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = AppLocalizations.of(context).t('reportConnectionError');
      });
    } on ReportRepositoryException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } on Exception {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = AppLocalizations.of(context).t('reportConnectionError');
      });
    }
  }

  Future<void> _markRead(AppNotification notification) async {
    if (notification.isRead || !_markingRead.add(notification.id)) return;
    try {
      await widget.reportRepository.markNotificationRead(notification.id);
      if (!mounted) return;
      final index = _notifications.indexWhere(
        (item) => item.id == notification.id,
      );
      final readAt = DateTime.now();
      setState(() {
        if (index != -1 && !_notifications[index].isRead) {
          _notifications[index] = _notifications[index].copyWith(
            readAt: readAt,
          );
        }
        final selected = _selectedNotification;
        if (selected?.id == notification.id) {
          _selectedNotification = selected!.copyWith(readAt: readAt);
        }
      });
      widget.onUnreadChanged?.call(_unreadCount);
    } on ReportConnectionException {
      if (mounted) {
        _showError(AppLocalizations.of(context).t('reportConnectionError'));
      }
    } on ReportRepositoryException catch (error) {
      if (!mounted) return;
      _showError(error.message);
    } finally {
      _markingRead.remove(notification.id);
    }
  }

  Future<void> _openNotification(AppNotification notification) async {
    setState(() => _selectedNotification = notification);
    await _markRead(notification);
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
    final selectedNotification = _selectedNotification;
    if (selectedNotification != null) {
      final detail = _NotificationDetail(
        notification: selectedNotification,
        embedded: widget.embedded,
        onBack: () => setState(() => _selectedNotification = null),
        onOpenReport:
            selectedNotification.reportDatabaseId != null &&
                (widget.onOpenReport != null ||
                    widget.user.role == UserRole.reporter)
            ? () => _openReport(selectedNotification.reportDatabaseId!)
            : null,
        openingReport: _openingReport,
        onOpenReportingStatus: widget.user.role == UserRole.reporter
            ? () => openReportingStatus(
                context,
                widget.user,
                widget.reportRepository,
              )
            : null,
      );
      return widget.embedded ? detail : Scaffold(body: detail);
    }
    final content = SafeArea(
      bottom: !widget.embedded,
      child: RefreshIndicator(
        onRefresh: _loadNotifications,
        child: ListView(
          key: const Key('inbox-list'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            20,
            widget.embedded ? 28 : 16,
            20,
            widget.embedded
                ? FloatingBottomBarFrame.bodyBottomPadding(context)
                : 32,
          ),
          children: [
            if (!widget.embedded) ...[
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
              const SizedBox(height: 24),
            ],
            Text(
              strings.inbox,
              style: Theme.of(context).textTheme.displaySmall,
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(strings.dataLabel('All')),
                  selected: !_unreadOnly,
                  showCheckmark: false,
                  side: BorderSide.none,
                  selectedColor: colors.secondary,
                  labelStyle: TextStyle(
                    color: _unreadOnly
                        ? colors.onPrimaryContainer
                        : colors.onSecondary,
                  ),
                  backgroundColor: colors.primaryContainer,
                  onSelected: (_) => setState(() => _unreadOnly = false),
                ),
                ChoiceChip(
                  label: Text(strings.t('unread')),
                  selected: _unreadOnly,
                  showCheckmark: false,
                  side: BorderSide.none,
                  selectedColor: colors.secondary,
                  labelStyle: TextStyle(
                    color: _unreadOnly
                        ? colors.onSecondary
                        : colors.onPrimaryContainer,
                  ),
                  backgroundColor: colors.primaryContainer,
                  onSelected: (_) => setState(() => _unreadOnly = true),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              _InboxEmptyState(
                icon: Icons.cloud_off_outlined,
                message: strings.t('notificationLoadError'),
                action: TextButton(
                  onPressed: _loadNotifications,
                  child: Text(strings.t('retry')),
                ),
              )
            else if (_displayedNotifications.isEmpty)
              _InboxEmptyState(
                icon: _unreadOnly
                    ? Icons.done_all_rounded
                    : Icons.notifications_none_rounded,
                message: strings.t(
                  _unreadOnly ? 'noUnreadNotifications' : 'noNotifications',
                ),
              )
            else
              for (final notification in _displayedNotifications) ...[
                _NotificationCard(
                  notification: notification,
                  onTap: () => _openNotification(notification),
                ),
                const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
    return widget.embedded ? content : Scaffold(body: content);
  }
}

class _InboxEmptyState extends StatelessWidget {
  const _InboxEmptyState({
    required this.icon,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Icon(icon, size: 42, color: colors.primary),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 8), action!],
        ],
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final presentation = _notificationPresentation(notification, strings);
    final preview =
        notification.reportTitle ??
        notification.reportNumber ??
        presentation.body;

    return Material(
      key: Key('inbox-notification-${notification.id}'),
      color: notification.isRead
          ? colors.surfaceContainerLow
          : presentation.isAlert
          ? colors.errorContainer.withValues(alpha: 0.55)
          : colors.primaryContainer.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: presentation.isAlert ? colors.error : colors.surface,
                ),
                child: Icon(
                  presentation.icon,
                  size: 21,
                  color: presentation.isAlert ? colors.onError : colors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      presentation.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatNotificationDate(notification.createdAt),
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (!notification.isRead)
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: presentation.isAlert ? colors.error : colors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationDetail extends StatelessWidget {
  const _NotificationDetail({
    required this.notification,
    required this.embedded,
    required this.onBack,
    this.onOpenReportingStatus,
    this.onOpenReport,
    required this.openingReport,
  });

  final AppNotification notification;
  final bool embedded;
  final VoidCallback onBack;
  final VoidCallback? onOpenReportingStatus;
  final VoidCallback? onOpenReport;
  final bool openingReport;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final presentation = _notificationPresentation(notification, strings);
    return SafeArea(
      bottom: !embedded,
      child: ListView(
        key: const Key('notification-detail'),
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          embedded ? FloatingBottomBarFrame.bodyBottomPadding(context) : 32,
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              key: const Key('notification-detail-back'),
              onPressed: onBack,
              tooltip: strings.back,
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              padding: const EdgeInsets.all(12),
              style: IconButton.styleFrom(
                side: BorderSide(color: colors.outline, width: 1.2),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            strings.t('notificationDetails'),
            style: Theme.of(context).textTheme.displaySmall,
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: presentation.isAlert
                  ? colors.errorContainer.withValues(alpha: 0.55)
                  : colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: presentation.isAlert
                        ? colors.error
                        : colors.primaryContainer,
                  ),
                  child: Icon(
                    presentation.icon,
                    color: presentation.isAlert
                        ? colors.onError
                        : colors.primary,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  presentation.title,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  presentation.body,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 16,
                    height: 1.4,
                  ),
                ),
                if (notification.type == 'new_comment' &&
                    notification.commentBody?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 18),
                  Text(
                    strings.t('comment'),
                    style: TextStyle(
                      color: colors.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    key: const Key('notification-comment-body'),
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: colors.outlineVariant),
                    ),
                    child: Text(
                      notification.commentBody!.trim(),
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 15,
                        height: 1.4,
                      ),
                    ),
                  ),
                ] else if (notification.type == 'new_comment') ...[
                  const SizedBox(height: 12),
                  Text(strings.t('commentPreviewUnavailable')),
                ],
                const SizedBox(height: 20),
                Divider(color: colors.outlineVariant),
                if (notification.reportNumber != null)
                  _NotificationDetailRow(
                    label: strings.t('report'),
                    value: notification.reportNumber!,
                  ),
                if (notification.reportTitle != null)
                  _NotificationDetailRow(
                    label: strings.t('problemTitle'),
                    value: notification.reportTitle!,
                  ),
                if (notification.status != null)
                  _NotificationDetailRow(
                    label: strings.t('status'),
                    value: strings.dataLabel(notification.status!),
                  ),
                if (notification.actorName != null)
                  _NotificationDetailRow(
                    label: strings.t('from'),
                    value: notification.actorName!,
                  ),
                if (notification.moderationReason case final reason?)
                  _NotificationDetailRow(
                    label: strings.t('strikeReasonHint'),
                    value: reason,
                  ),
                if (notification.moderationDeadline case final deadline?)
                  _NotificationDetailRow(
                    label: strings.t(
                      notification.type == 'suspension_started' ||
                              notification.type == 'suspension_ended'
                          ? 'reportingResumeDate'
                          : 'strikeExpiryDate',
                    ),
                    value: formatReportingDate(context, deadline),
                  ),
                _NotificationDetailRow(
                  label: strings.t('received'),
                  value: _formatNotificationDate(notification.createdAt),
                ),
              ],
            ),
          ),
          if (_moderationTitle(notification.type) != null &&
              onOpenReportingStatus != null)
            TextButton(
              onPressed: onOpenReportingStatus,
              child: Text(strings.t('reportingStatus')),
            ),
          if (onOpenReport != null) ...[
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('inbox-view-report'),
              onPressed: openingReport ? null : onOpenReport,
              child: Text(
                strings.t(openingReport ? 'openingReport' : 'viewReport'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NotificationDetailRow extends StatelessWidget {
  const _NotificationDetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: colors.primary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(color: colors.onSurface)),
        ],
      ),
    );
  }
}

class _NotificationPresentation {
  const _NotificationPresentation({
    required this.title,
    required this.body,
    required this.icon,
    required this.isAlert,
  });

  final String title;
  final String body;
  final IconData icon;
  final bool isAlert;
}

String? _moderationTitle(String type) => switch (type) {
  'strike_issued' => 'strikeIssued',
  'strike_final_warning' => 'strikeFinalWarning',
  'strike_overturned' => 'strikeOverturned',
  'strike_reviewed' => 'strikeUpheld',
  'strike_appealed' => 'strikeReviewRequested',
  'suspension_started' => 'suspensionStarted',
  'suspension_ended' => 'suspensionEnded',
  _ => null,
};

_NotificationPresentation _notificationPresentation(
  AppNotification notification,
  AppLocalizations strings,
) {
  final report = notification.reportNumber ?? notification.reportTitle ?? '';
  final status = notification.status == null
      ? ''
      : strings.dataLabel(notification.status!);
  final actor = notification.actorName ?? 'FASHILITTY';
  final moderationTitle = _moderationTitle(notification.type);
  if (moderationTitle != null) {
    return _NotificationPresentation(
      title: strings.t(moderationTitle),
      body: strings.t('${moderationTitle}Body', {'report': report}),
      icon: Icons.shield_outlined,
      isAlert:
          notification.type == 'strike_issued' ||
          notification.type == 'strike_final_warning' ||
          notification.type == 'suspension_started',
    );
  }
  final titleKey = switch (notification.type) {
    'new_report' => 'newReportNotification',
    'new_comment' => 'newCommentNotification',
    'report_escalated' => 'reportEscalatedNotification',
    _ => 'reportUpdatedNotification',
  };
  final bodyKey = switch (notification.type) {
    'new_report' => 'newReportNotificationBody',
    'new_comment' => 'newCommentNotificationBody',
    'report_escalated' => 'reportEscalatedNotificationBody',
    _ => 'reportUpdatedNotificationBody',
  };
  final icon = switch (notification.type) {
    'new_report' => Icons.assignment_add,
    'new_comment' => Icons.chat_bubble_outline_rounded,
    'report_escalated' => Icons.priority_high_rounded,
    _ => Icons.update_rounded,
  };
  return _NotificationPresentation(
    title: strings.t(titleKey),
    body: strings.t(bodyKey, {
      'report': report,
      'status': status,
      'actor': actor,
    }),
    icon: icon,
    isAlert: notification.type == 'report_escalated',
  );
}

String _formatNotificationDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '$day/$month/${date.year} · $hour:$minute';
}
