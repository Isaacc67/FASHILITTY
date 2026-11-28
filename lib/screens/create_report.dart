import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/maintenance_report.dart';

class CreateReportScreen extends StatefulWidget {
  const CreateReportScreen({required this.reportId, super.key});

  final String reportId;

  @override
  State<CreateReportScreen> createState() => _CreateReportScreenState();
}

class _CreateReportScreenState extends State<CreateReportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  String? _selectedLocation;
  String? _selectedCategory;

  final _locations = ['H206', 'D303E', 'K105'];

  final _categories = ['Electrical', 'Plumbing', 'Furniture', 'Equipment'];

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _submitReport() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final report = MaintenanceReport(
      id: widget.reportId,
      title: _titleController.text.trim(),
      location: _selectedLocation!,
      category: _selectedCategory!,
      description: _descriptionController.text.trim(),
    );

    Navigator.pop(context, report);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: 72,
        leading: TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.back),
        ),
        title: Text(strings.t('createReport')),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: strings.t('problemTitle'),
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return strings.t('enterProblemTitle');
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _selectedLocation,
              decoration: InputDecoration(
                labelText: strings.t('location'),
                border: OutlineInputBorder(),
              ),
              items: _locations
                  .map(
                    (location) => DropdownMenuItem(
                      value: location,
                      child: Text(location),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                setState(() {
                  _selectedLocation = value;
                });
              },
              validator: (value) {
                if (value == null) {
                  return strings.t('selectLocation');
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _selectedCategory,
              decoration: InputDecoration(
                labelText: strings.t('category'),
                border: OutlineInputBorder(),
              ),
              items: _categories
                  .map(
                    (category) => DropdownMenuItem(
                      value: category,
                      child: Text(strings.dataLabel(category)),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                setState(() {
                  _selectedCategory = value;
                });
              },
              validator: (value) {
                if (value == null) {
                  return strings.t('selectCategory');
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: strings.t('description'),
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return strings.t('describeProblem');
                }
                return null;
              },
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _submitReport,
              child: Text(strings.t('submitReport')),
            ),
          ],
        ),
      ),
    );
  }
}
