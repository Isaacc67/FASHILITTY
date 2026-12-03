import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import '../models/maintenance_report.dart';
import '../widgets/navigation/floating_dashboard_chrome.dart';
import '../widgets/profile/profile_avatar.dart';
import 'profile_screen.dart';

class TechnicianDashboardScreen extends StatefulWidget {
  const TechnicianDashboardScreen({
    required this.reports,
    required this.user,
    required this.onLogout,
    super.key,
  });

  final List<MaintenanceReport> reports;
  final AppUser user;
  final VoidCallback onLogout;

  @override
  State<TechnicianDashboardScreen> createState() =>
      _TechnicianDashboardScreenState();
}

class _TechnicianDashboardScreenState extends State<TechnicianDashboardScreen> {
  int _selectedTab = 0;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final assignedReports = widget.reports
        .where(
          (report) =>
              report.assignedTechnician.startsWith(widget.user.fullName),
        )
        .toList();

    return Scaffold(
      extendBody: true,
      bottomNavigationBar: _TechnicianNavigation(
        selectedIndex: _selectedTab,
        onSelected: (index) => setState(() => _selectedTab = index),
      ),
      body: IndexedStack(
        index: _selectedTab,
        children: [
          SafeArea(
            bottom: false,
            child: Stack(
              children: [
                ListView(
                  padding: const EdgeInsets.fromLTRB(
                    20,
                    FloatingDashboardTopBar.height + 12,
                    20,
                    120,
                  ),
                  children: [
                    Text(
                      strings.t('welcome', {'name': widget.user.fullName}),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${widget.user.institutionalId} · ${strings.t('roleTechnician')}',
                    ),
                    const SizedBox(height: 24),
                    Text(
                      strings.t('assignedJobs'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    if (assignedReports.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(strings.t('noAssignedJobs')),
                        ),
                      ),
                    for (final report in assignedReports)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                report.title,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 6),
                              Text('${report.id} · ${report.location}'),
                              Text(
                                '${strings.dataLabel(report.priority)} · '
                                '${strings.dataLabel(report.status)}',
                              ),
                              if (report.dueAt != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  '${strings.t('dueDate')}: '
                                  '${report.dueAt!.day}/${report.dueAt!.month}/${report.dueAt!.year}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                              if (report.internalNotes.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.lock_outline_rounded,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            strings.t('internalNotes'),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(report.internalNotes),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                FloatingDashboardTopBar(
                  child: Row(
                    children: [
                      Tooltip(
                        message: strings.t('openProfile'),
                        child: InkWell(
                          onTap: () => setState(() => _selectedTab = 1),
                          customBorder: const CircleBorder(),
                          child: ProfileAvatar(
                            fullName: widget.user.fullName,
                            avatarPath: widget.user.avatarPath,
                            radius: 28,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        strings.t('technicianDashboard'),
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          ProfileScreen(
            user: widget.user,
            onLogout: widget.onLogout,
            embedded: true,
          ),
        ],
      ),
    );
  }
}

class _TechnicianNavigation extends StatelessWidget {
  const _TechnicianNavigation({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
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
              left: selectedIndex * constraints.maxWidth / 2,
              top: 0,
              bottom: 0,
              width: constraints.maxWidth / 2,
              child: Container(
                key: const Key('technician-bottom-nav-highlight'),
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(32),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: _TechnicianNavItem(
                    icon: Icons.home_outlined,
                    label: strings.t('dashboard'),
                    onTap: () => onSelected(0),
                  ),
                ),
                Expanded(
                  child: _TechnicianNavItem(
                    icon: Icons.person_outline_rounded,
                    label: strings.t('profile'),
                    onTap: () => onSelected(1),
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

class _TechnicianNavItem extends StatelessWidget {
  const _TechnicianNavItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: colors.primary, size: 24),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(color: colors.onSurface, fontSize: 12)),
        ],
      ),
    );
  }
}
