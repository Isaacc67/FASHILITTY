import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_notification.dart';
import '../models/app_user.dart';
import '../services/reports/report_repository.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen({
    required this.user,
    required this.reportRepository,
    super.key,
    this.embedded = false,
    this.onUnreadChanged,
  });

  final AppUser user;
  final ReportRepository reportRepository;
  final bool embedded;
  final ValueChanged<int>? onUnreadChanged;

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  final List<AppNotification> _notifications = [];
  bool _loading = true;
  bool _unreadOnly = false;
  String? _error;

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
    if (notification.isRead) return;
    try {
      await widget.reportRepository.markNotificationRead(notification.id);
      if (!mounted) return;
      final index = _notifications.indexWhere(
        (item) => item.id == notification.id,
      );
      if (index != -1) {
        setState(() {
          _notifications[index] = notification.copyWith(readAt: DateTime.now());
        });
        widget.onUnreadChanged?.call(_unreadCount);
      }
    } on ReportRepositoryException catch (error) {
      if (!mounted) return;
      _showError(error.message);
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
    final content = SafeArea(
      child: RefreshIndicator(
        onRefresh: _loadNotifications,
        child: ListView(
          key: const Key('inbox-list'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            20,
            widget.embedded ? 28 : 16,
            20,
            widget.embedded ? 118 : 32,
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
                  backgroundColor: colors.primaryContainer,
                  onSelected: (_) => setState(() => _unreadOnly = false),
                ),
                ChoiceChip(
                  label: Text(strings.t('unread')),
                  selected: _unreadOnly,
                  showCheckmark: false,
                  side: BorderSide.none,
                  selectedColor: colors.secondary,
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
                  onTap: () => _markRead(notification),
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
    final report = notification.reportNumber ?? notification.reportTitle ?? '';
    final status = notification.status == null
        ? ''
        : strings.dataLabel(notification.status!);
    final actor = notification.actorName ?? 'FASHILITTY';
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
    final isAlert = notification.type == 'report_escalated';
    final icon = switch (notification.type) {
      'new_report' => Icons.assignment_add,
      'new_comment' => Icons.chat_bubble_outline_rounded,
      'report_escalated' => Icons.priority_high_rounded,
      _ => Icons.update_rounded,
    };

    return Material(
      key: Key('inbox-notification-${notification.id}'),
      color: notification.isRead
          ? colors.surfaceContainerLow
          : isAlert
          ? colors.errorContainer.withValues(alpha: 0.55)
          : colors.primaryContainer.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isAlert ? colors.error : colors.surface,
                ),
                child: Icon(
                  icon,
                  color: isAlert ? colors.onError : colors.primary,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            strings.t(titleKey),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (!notification.isRead)
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: isAlert ? colors.error : colors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      strings.t(bodyKey, {
                        'report': report,
                        'status': status,
                        'actor': actor,
                      }),
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                    if (notification.reportTitle != null) ...[
                      const SizedBox(height: 5),
                      Text(
                        notification.reportTitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      _formatDate(notification.createdAt),
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/${date.year} · $hour:$minute';
  }
}
