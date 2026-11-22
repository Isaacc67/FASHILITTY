import 'package:material_ui/material_ui.dart';

import '../models/maintenance_report.dart';
import '../models/technician.dart';

class TechnicianManagementScreen extends StatefulWidget {
  const TechnicianManagementScreen({
    required this.technicians,
    required this.reports,
    super.key,
  });

  final List<Technician> technicians;
  final List<MaintenanceReport> reports;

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

  Future<void> _openTechnicianForm([Technician? technician]) async {
    final nameController = TextEditingController(text: technician?.name ?? '');
    final specialtyController = TextEditingController(
      text: technician?.specialty ?? '',
    );
    final oldAssignmentLabel = technician?.assignmentLabel;

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          scrollable: true,
          title: Text(
            technician == null ? 'Add Technician' : 'Edit Technician',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: specialtyController,
                decoration: const InputDecoration(labelText: 'Specialty'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (nameController.text.trim().isEmpty ||
                    specialtyController.text.trim().isEmpty) {
                  return;
                }
                Navigator.pop(context, true);
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (saved == true) {
      setState(() {
        if (technician == null) {
          widget.technicians.add(
            Technician(
              name: nameController.text.trim(),
              specialty: specialtyController.text.trim(),
            ),
          );
        } else {
          technician.name = nameController.text.trim();
          technician.specialty = specialtyController.text.trim();
          for (final report in widget.reports) {
            if (report.assignedTechnician == oldAssignmentLabel) {
              report.assignedTechnician = technician.assignmentLabel;
            }
          }
        }
      });
    }

    await Future<void>.delayed(const Duration(milliseconds: 300));
    nameController.dispose();
    specialtyController.dispose();
  }

  Future<void> _removeTechnician(Technician technician) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Remove Technician'),
          content: Text(
            'Remove ${technician.name}? Their assigned reports will become unassigned.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      setState(() {
        for (final report in widget.reports) {
          if (report.assignedTechnician == technician.assignmentLabel) {
            report.assignedTechnician = 'Unassigned';
          }
        }
        widget.technicians.remove(technician);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: 72,
        leading: TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Back'),
        ),
        title: const Text('Technicians'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton(
            onPressed: _openTechnicianForm,
            child: const Text('Add Technician'),
          ),
          const SizedBox(height: 16),
          if (widget.technicians.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No technicians added.'),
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
                    Text('Specialty: ${technician.specialty}'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Expanded(child: Text('Available for assignment')),
                        Switch(
                          value: technician.isAvailable,
                          onChanged: (value) {
                            setState(() => technician.isAvailable = value);
                          },
                        ),
                      ],
                    ),
                    if (_activeReportsFor(technician).isEmpty)
                      const Text('No active assignment')
                    else ...[
                      const Text('Active assignments:'),
                      for (final report in _activeReportsFor(technician))
                        Text('${report.id} · ${report.title}'),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => _openTechnicianForm(technician),
                          child: const Text('Edit'),
                        ),
                        TextButton(
                          onPressed: () => _removeTechnician(technician),
                          child: const Text('Remove'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
