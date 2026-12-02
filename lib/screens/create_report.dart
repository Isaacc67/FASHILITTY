import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import '../services/reports/report_repository.dart';

class CreateReportScreen extends StatefulWidget {
  const CreateReportScreen({
    required this.reporter,
    required this.reportRepository,
    super.key,
  });

  final AppUser reporter;
  final ReportRepository reportRepository;

  @override
  State<CreateReportScreen> createState() => _CreateReportScreenState();
}

class _CreateReportScreenState extends State<CreateReportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _imagePicker = ImagePicker();

  static const _locations = [
    'Block H · Room H206',
    'Block D · Room D303E',
    'Block K · Room K105',
    'Library',
    'Cafeteria',
  ];
  static const _categories = [
    'Electrical',
    'Plumbing',
    'Furniture',
    'Equipment',
  ];

  String? _selectedLocation;
  String? _selectedCategory;
  Uint8List? _evidenceBytes;
  String? _evidenceExtension;
  String? _submitError;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickEvidence(ImageSource source) async {
    Navigator.pop(context);
    try {
      final image = await _imagePicker.pickImage(
        source: source,
        imageQuality: 82,
        maxWidth: 1800,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      if (bytes.length > 5 * 1024 * 1024) {
        setState(
          () =>
              _submitError = AppLocalizations.of(context)
                  .t('reportImageTooLarge'),
        );
        return;
      }
      setState(() {
        _evidenceBytes = bytes;
        final extension = image.name.split('.').last.toLowerCase();
        _evidenceExtension = {'jpg', 'jpeg', 'png', 'webp'}.contains(extension)
            ? extension
            : 'jpg';
        _submitError = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _submitError = AppLocalizations.of(context).t('reportPhotoError'),
        );
      }
    }
  }

  void _showPhotoOptions() {
    final strings = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text(strings.t('takePhoto')),
                onTap: () => _pickEvidence(ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(strings.t('chooseFromLibrary')),
                onTap: () => _pickEvidence(ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submitReport() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });
    try {
      final report = await widget.reportRepository.createReport(
        reporter: widget.reporter,
        title: _titleController.text,
        location: _selectedLocation!,
        category: _selectedCategory!,
        description: _descriptionController.text,
        evidenceBytes: _evidenceBytes,
        evidenceExtension: _evidenceExtension,
      );
      if (mounted) Navigator.pop(context, report);
    } on ReportRepositoryException catch (error) {
      if (mounted) setState(() => _submitError = error.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  key: const Key('create-report-back-button'),
                  onPressed: _isSubmitting
                      ? null
                      : () => Navigator.pop(context),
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
                strings.t('createReport'),
                style: Theme.of(context).textTheme.displaySmall,
              ),
              const SizedBox(height: 12),
              Text(
                strings.t('createReportSubtitle'),
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.w400),
              ),
              const SizedBox(height: 22),
              _ReportTextField(
                controller: _titleController,
                hintText: strings.t('problemTitle'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? strings.t('enterProblemTitle')
                    : null,
              ),
              const SizedBox(height: 14),
              _ReportDropdown(
                value: _selectedLocation,
                hint: strings.t('location'),
                values: _locations,
                label: (value) => value,
                onChanged: (value) => setState(() => _selectedLocation = value),
                validator: (value) =>
                    value == null ? strings.t('selectLocation') : null,
              ),
              const SizedBox(height: 14),
              _ReportDropdown(
                value: _selectedCategory,
                hint: strings.t('category'),
                values: _categories,
                label: strings.dataLabel,
                onChanged: (value) => setState(() => _selectedCategory = value),
                validator: (value) =>
                    value == null ? strings.t('selectCategory') : null,
              ),
              const SizedBox(height: 14),
              _ReportTextField(
                controller: _descriptionController,
                hintText: strings.t('description'),
                minLines: 5,
                maxLines: 7,
                validator: (value) => value == null || value.trim().isEmpty
                    ? strings.t('describeProblem')
                    : null,
              ),
              const SizedBox(height: 16),
              InkWell(
                key: const Key('add-report-photo'),
                onTap: _isSubmitting ? null : _showPhotoOptions,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: colors.outline, width: 1.2),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.outline),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: _evidenceBytes == null
                            ? Icon(
                                Icons.photo_camera_outlined,
                                color: colors.primary,
                              )
                            : Image.memory(_evidenceBytes!, fit: BoxFit.cover),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _evidenceBytes == null
                                  ? strings.t('addPhotoEvidence')
                                  : strings.t('photoAdded'),
                              style: TextStyle(
                                color: colors.onSurface,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(strings.t('photoEvidenceHelp')),
                          ],
                        ),
                      ),
                      if (_evidenceBytes != null)
                        IconButton(
                          onPressed: () => setState(() {
                            _evidenceBytes = null;
                            _evidenceExtension = null;
                          }),
                          icon: const Icon(Icons.close_rounded),
                        ),
                    ],
                  ),
                ),
              ),
              if (_submitError != null) ...[
                const SizedBox(height: 14),
                Text(
                  _submitError!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.error),
                ),
              ],
              const SizedBox(height: 34),
              ElevatedButton(
                onPressed: _isSubmitting ? null : _submitReport,
                child: _isSubmitting
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(strings.t('submitReport')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportTextField extends StatelessWidget {
  const _ReportTextField({
    required this.controller,
    required this.hintText,
    required this.validator,
    this.minLines = 1,
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final String hintText;
  final FormFieldValidator<String> validator;
  final int minLines;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      minLines: minLines,
      maxLines: maxLines,
      validator: validator,
      decoration: InputDecoration(
        hintText: hintText,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 20,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class _ReportDropdown extends StatelessWidget {
  const _ReportDropdown({
    required this.value,
    required this.hint,
    required this.values,
    required this.label,
    required this.onChanged,
    required this.validator,
  });

  final String? value;
  final String hint;
  final List<String> values;
  final String Function(String) label;
  final ValueChanged<String?> onChanged;
  final FormFieldValidator<String> validator;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      hint: Text(hint),
      validator: validator,
      icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
      decoration: InputDecoration(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 18,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
        ),
      ),
      items: values
          .map(
            (value) =>
                DropdownMenuItem(value: value, child: Text(label(value))),
          )
          .toList(),
      onChanged: onChanged,
    );
  }
}
