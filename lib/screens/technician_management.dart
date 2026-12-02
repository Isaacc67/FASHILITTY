import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/maintenance_report.dart';
import '../models/technician.dart';
import '../services/users/technician_repository.dart';

class TechnicianManagementScreen extends StatefulWidget {
  const TechnicianManagementScreen({
    required this.technicians,
    required this.reports,
    required this.technicianRepository,
    super.key,
    this.embedded = false,
  });

  final List<Technician> technicians;
  final List<MaintenanceReport> reports;
  final TechnicianRepository technicianRepository;
  final bool embedded;

  @override
  State<TechnicianManagementScreen> createState() =>
      _TechnicianManagementScreenState();
}

class _TechnicianManagementScreenState
    extends State<TechnicianManagementScreen> {
  List<MaintenanceReport> _activeReportsFor(Technician technician) {
    return widget.reports
        .where(
          (report) =>
              report.assignedTechnician == technician.assignmentLabel &&
              report.status != 'Resolved',
        )
        .toList();
  }

  Future<void> _editTechnician(Technician technician) async {
    final strings = AppLocalizations.of(context);
    final specialtyController = TextEditingController(
      text: technician.specialty,
    );
    final oldAssignmentLabel = technician.assignmentLabel;

    final specialty = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.t('editTechnician', {'name': technician.name})),
        content: TextField(
          controller: specialtyController,
          decoration: InputDecoration(labelText: strings.t('specialty')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () {
              final value = specialtyController.text.trim();
              if (value.isNotEmpty) Navigator.pop(context, value);
            },
            child: Text(strings.t('save')),
          ),
        ],
      ),
    );
    specialtyController.dispose();
    if (specialty == null) return;

    final previousSpecialty = technician.specialty;
    technician.specialty = specialty;
    try {
      await widget.technicianRepository.updateTechnician(technician);
      if (!mounted) return;
      setState(() {
        for (final report in widget.reports) {
          if (report.assignedTechnician == oldAssignmentLabel) {
            report.assignedTechnician = technician.assignmentLabel;
          }
        }
      });
    } on TechnicianRepositoryException catch (error) {
      technician.specialty = previousSpecialty;
      if (mounted) _showError(error.message);
    }
  }

  Future<void> _setAvailability(Technician technician, bool isAvailable) async {
    final previousValue = technician.isAvailable;
    setState(() => technician.isAvailable = isAvailable);
    try {
      await widget.technicianRepository.updateTechnician(technician);
    } on TechnicianRepositoryException catch (error) {
      if (!mounted) return;
      setState(() => technician.isAvailable = previousValue);
      _showError(error.message);
    }
  }

  void _showError(String message) {
    final localizedMessage = AppLocalizations.of(context).errorMessage(message);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(localizedMessage)));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final content = SafeArea(
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          widget.embedded ? 28 : 16,
          16,
          widget.embedded ? 110 : 32,
        ),
        children: [
          if (widget.embedded) ...[
            Text(
              strings.t('technicians'),
              style: Theme.of(context).textTheme.displaySmall,
            ),
            const SizedBox(height: 20),
          ],
          if (widget.technicians.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(strings.t('noTechnicians')),
              ),
            ),
          for (final technician in widget.technicians)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      technician.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(technician.institutionalId),
                    Text(
                      strings.t('specialtyLabel', {
                        'value': strings.dataLabel(technician.specialty),
                      }),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: Text(strings.t('availableAssignment'))),
                        Switch(
                          value: technician.isAvailable,
                          onChanged: (value) =>
                              _setAvailability(technician, value),
                        ),
                      ],
                    ),
                    if (_activeReportsFor(technician).isEmpty)
                      Text(strings.t('noActiveAssignment'))
                    else ...[
                      Text(strings.t('activeAssignments')),
                      for (final report in _activeReportsFor(technician))
                        Text('${report.id} · ${report.title}'),
                    ],
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => _editTechnician(technician),
                        child: Text(strings.t('editSpecialty')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    if (widget.embedded) return content;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: 72,
        leading: TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.back),
        ),
        title: Text(strings.t('technicians')),
      ),
      body: content,
    );
  }
}
