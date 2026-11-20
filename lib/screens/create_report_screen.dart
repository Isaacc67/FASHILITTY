import 'package:material_ui/material_ui.dart';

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
  bool _hasPhoto = false;

  final _locations = [
    'Block A - Room A204',
    'Block B - Lab B305',
    'Block C - Room C101',
    'Library - Level 2',
  ];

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
      hasPhoto: _hasPhoto,
    );

    Navigator.pop(context, report);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Report')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Problem title',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter a problem title.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _selectedLocation,
              decoration: const InputDecoration(
                labelText: 'Location',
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
                  return 'Please select a location.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _selectedCategory,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
              items: _categories
                  .map(
                    (category) => DropdownMenuItem(
                      value: category,
                      child: Text(category),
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
                  return 'Please select a category.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Description',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please describe the problem.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _hasPhoto = !_hasPhoto;
                });
              },
              icon: Icon(
                _hasPhoto ? Icons.check_circle : Icons.add_a_photo_outlined,
              ),
              label: Text(
                _hasPhoto ? 'Photo evidence added' : 'Add photo evidence',
              ),
            ),
            if (_hasPhoto)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Photo attached. Tap the button again to remove it.',
                  style: TextStyle(color: Colors.green),
                ),
              ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _submitReport,
              icon: const Icon(Icons.send),
              label: const Text('Submit Report'),
            ),
          ],
        ),
      ),
    );
  }
}
