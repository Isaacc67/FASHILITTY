import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/maintenance_report.dart';
import '../models/technician.dart';

class AdminReportEditResult {
  const AdminReportEditResult({
    required this.status,
    required this.priority,
    required this.technicianId,
    required this.category,
    required this.location,
    required this.dueAt,
    required this.internalNotes,
  });

  final String status;
  final String priority;
  final String? technicianId;
  final String category;
  final String location;
  final DateTime? dueAt;
  final String internalNotes;
}

class AdminEditReportScreen extends StatefulWidget {
  const AdminEditReportScreen({
    required this.report,
    required this.technicians,
    super.key,
  });

  final MaintenanceReport report;
  final List<Technician> technicians;

  @override
  State<AdminEditReportScreen> createState() => _AdminEditReportScreenState();
}

class _AdminEditReportScreenState extends State<AdminEditReportScreen> {
  static const _statuses = [
    'Submitted',
    'Under Review',
    'In Progress',
    'Resolved',
  ];
  static const _priorities = ['Unassessed', 'Low', 'Medium', 'High'];

  late String _status;
  late String _priority;
  String? _technicianId;
  late final TextEditingController _categoryController;
  late final TextEditingController _locationController;
  late final TextEditingController _internalNotesController;
  DateTime? _dueAt;

  @override
  void initState() {
    super.initState();
    _status = widget.report.status;
    _priority = widget.report.priority;
    _technicianId = widget.report.assignedTechnicianId;
    _categoryController = TextEditingController(text: widget.report.category);
    _locationController = TextEditingController(text: widget.report.location);
    _internalNotesController = TextEditingController(
      text: widget.report.internalNotes,
    );
    _dueAt = widget.report.dueAt;
  }

  @override
  void dispose() {
    _categoryController.dispose();
    _locationController.dispose();
    _internalNotesController.dispose();
    super.dispose();
  }

  void _save() {
    if (_categoryController.text.trim().length < 2 ||
        _locationController.text.trim().length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).t('classificationRequired'),
          ),
        ),
      );
      return;
    }
    if ((_status == 'In Progress' || _status == 'Resolved') &&
        _technicianId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).t('technicianRequiredForStatus'),
          ),
        ),
      );
      return;
    }
    if (_technicianId != null) {
      final technician = widget.technicians.firstWhere(
        (item) => item.id == _technicianId,
      );
      final keepingExisting =
          widget.report.assignedTechnicianId == technician.id;
      if (!technician.isAvailable && !keepingExisting) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).t('technicianUnavailableError'),
            ),
          ),
        );
        return;
      }
    }
    Navigator.pop(
      context,
      AdminReportEditResult(
        status: _status,
        priority: _priority,
        technicianId: _technicianId,
        category: _categoryController.text.trim(),
        location: _locationController.text.trim(),
        dueAt: _dueAt,
        internalNotes: _internalNotesController.text.trim(),
      ),
    );
  }

  Future<void> _selectDueDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _dueAt ?? now.add(const Duration(days: 3)),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (selected != null && mounted) setState(() => _dueAt = selected);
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
            const SizedBox(height: 26),
            Text(
              strings.t('manageReport'),
              style: Theme.of(context).textTheme.displaySmall,
            ),
            const SizedBox(height: 6),
            Text(
              '${widget.report.id} · ${widget.report.title}',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 28),
            _SectionTitle(
              title: strings.t('reportWorkflow'),
              subtitle: strings.t('reportWorkflowHelp'),
            ),
            const SizedBox(height: 12),
            for (var index = 0; index < _statuses.length; index++) ...[
              _StatusOption(
                key: Key('report-status-${_statuses[index]}'),
                label: strings.dataLabel(_statuses[index]),
                description: strings.t('statusDescription$index'),
                icon: [
                  Icons.inbox_outlined,
                  Icons.rate_review_outlined,
                  Icons.handyman_outlined,
                  Icons.check_circle_outline_rounded,
                ][index],
                selected: _status == _statuses[index],
                onTap: () => setState(() => _status = _statuses[index]),
              ),
              if (index != _statuses.length - 1) const SizedBox(height: 8),
            ],
            const SizedBox(height: 28),
            _SectionTitle(
              title: strings.t('priority'),
              subtitle: strings.t('priorityHelp'),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final priority in _priorities)
                  ChoiceChip(
                    key: Key('report-priority-$priority'),
                    label: Text(strings.dataLabel(priority)),
                    selected: _priority == priority,
                    showCheckmark: false,
                    selectedColor: colors.secondary,
                    backgroundColor: colors.surfaceContainerLow,
                    side: BorderSide(color: colors.outlineVariant),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    onSelected: (_) => setState(() => _priority = priority),
                  ),
              ],
            ),
            const SizedBox(height: 28),
            _SectionTitle(
              title: strings.t('classification'),
              subtitle: strings.t('classificationHelp'),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('edit-report-category'),
              controller: _categoryController,
              decoration: InputDecoration(labelText: strings.t('category')),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('edit-report-location'),
              controller: _locationController,
              decoration: InputDecoration(labelText: strings.t('location')),
            ),
            const SizedBox(height: 28),
            _SectionTitle(
              title: strings.t('schedule'),
              subtitle: strings.t('scheduleHelp'),
            ),
            const SizedBox(height: 12),
            Material(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(18),
              child: ListTile(
                key: const Key('report-due-date'),
                onTap: _selectDueDate,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                leading: Icon(Icons.event_outlined, color: colors.primary),
                title: Text(
                  _dueAt == null
                      ? strings.t('setDueDate')
                      : '${_dueAt!.day}/${_dueAt!.month}/${_dueAt!.year}',
                ),
                subtitle: Text(strings.t('dueDateHelp')),
                trailing: _dueAt == null
                    ? const Icon(Icons.chevron_right_rounded)
                    : IconButton(
                        tooltip: strings.t('clearDueDate'),
                        onPressed: () => setState(() => _dueAt = null),
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
            const SizedBox(height: 28),
            _SectionTitle(
              title: strings.t('assignTechnician'),
              subtitle: strings.t('assignTechnicianHelp'),
            ),
            const SizedBox(height: 12),
            _TechnicianOption(
              key: const Key('technician-unassigned'),
              name: strings.dataLabel('Unassigned'),
              detail: strings.t('leaveUnassignedHelp'),
              available: null,
              selected: _technicianId == null,
              onTap: () => setState(() => _technicianId = null),
            ),
            const SizedBox(height: 8),
            for (final technician in widget.technicians) ...[
              _TechnicianOption(
                key: Key('technician-${technician.id}'),
                name: technician.name,
                detail:
                    '${technician.specialty} · ${technician.institutionalId}',
                available: technician.isAvailable,
                selected: _technicianId == technician.id,
                onTap:
                    technician.isAvailable ||
                        widget.report.assignedTechnicianId == technician.id
                    ? () => setState(() => _technicianId = technician.id)
                    : null,
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 20),
            _SectionTitle(
              title: strings.t('internalNotes'),
              subtitle: strings.t('internalNotesHelp'),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('report-internal-notes'),
              controller: _internalNotesController,
              minLines: 4,
              maxLines: 7,
              maxLength: 2000,
              decoration: InputDecoration(
                hintText: strings.t('internalNotesHint'),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              key: const Key('save-report-management'),
              onPressed: _save,
              child: Text(strings.t('saveChanges')),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: colors.onSurface,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        Text(subtitle),
      ],
    );
  }
}

class _StatusOption extends StatelessWidget {
  const _StatusOption({
    required this.label,
    required this.description,
    required this.icon,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final String description;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: selected ? colors.primaryContainer : colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: selected ? colors.secondary : colors.surface,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: colors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(description),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: selected ? colors.primary : colors.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TechnicianOption extends StatelessWidget {
  const _TechnicianOption({
    required this.name,
    required this.detail,
    required this.available,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String name;
  final String detail;
  final bool? available;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: selected ? colors.primaryContainer : colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Opacity(
          opacity: onTap == null ? 0.55 : 1,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: colors.surface,
                  foregroundColor: colors.primary,
                  child: const Icon(Icons.person_outline_rounded),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(detail),
                      if (available != null)
                        Text(
                          available!
                              ? AppLocalizations.of(context).t('available')
                              : AppLocalizations.of(context).t('unavailable'),
                          style: TextStyle(
                            color: available! ? colors.primary : colors.error,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(
                  selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                  color: selected ? colors.primary : colors.outline,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
