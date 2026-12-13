import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'reporting_status_screen.dart';

import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import '../services/reports/report_draft_store.dart';
import '../services/reports/report_repository.dart';
import '../widgets/reports/report_location_field.dart';

enum _LeaveReportChoice { save, discard }

class CreateReportScreen extends StatefulWidget {
  const CreateReportScreen({
    required this.reporter,
    required this.reportRepository,
    this.draftStore,
    super.key,
  });

  final AppUser reporter;
  final ReportRepository reportRepository;
  final ReportDraftStore? draftStore;

  @override
  State<CreateReportScreen> createState() => _CreateReportScreenState();
}

class _CreateReportScreenState extends State<CreateReportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationDetailsController = TextEditingController();
  final _imagePicker = ImagePicker();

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
  ReportingSuspendedException? _reportingSuspension;
  String? _photoError;
  bool _validateOnEdit = false;
  bool _isSubmitting = false;
  bool _isLoadingDraft = false;
  bool _isSavingDraft = false;
  bool _hasSavedDraft = false;
  String? _draftNotice;
  ReportDraft? _savedDraft;
  bool _isConfirmingExit = false;

  bool get _isBusy => _isSubmitting || _isSavingDraft;

  ReportDraft get _currentDraft => ReportDraft(
    title: _titleController.text,
    description: _descriptionController.text,
    location: _selectedLocation,
    locationDetails: _locationDetailsController.text,
    category: _selectedCategory,
    evidence: _evidenceBytes,
    evidenceExtension: _evidenceExtension,
  );

  bool get _hasUnsavedChanges {
    final current = _currentDraft;
    final saved = _savedDraft;
    if (saved == null) return !current.isEmpty;
    return current.title != saved.title ||
        current.description != saved.description ||
        current.location != saved.location ||
        current.locationDetails != saved.locationDetails ||
        current.category != saved.category ||
        current.evidence != saved.evidence ||
        current.evidenceExtension != saved.evidenceExtension;
  }

  @override
  void initState() {
    super.initState();
    _isLoadingDraft = widget.draftStore != null;
    if (_isLoadingDraft) _loadDraft();
  }

  Future<void> _loadDraft() async {
    try {
      final draft = await widget.draftStore!.load(widget.reporter.id);
      if (!mounted || draft == null) return;
      _titleController.text = draft.title;
      _descriptionController.text = draft.description;
      _locationDetailsController.text = draft.locationDetails;
      _selectedLocation = draft.location;
      _selectedCategory = _categories.contains(draft.category)
          ? draft.category
          : null;
      _evidenceBytes = draft.evidence;
      _evidenceExtension = draft.evidenceExtension;
      _savedDraft = _currentDraft;
      _hasSavedDraft = true;
      _draftNotice = 'reportDraftRestored';
    } catch (_) {
      if (mounted) _draftNotice = 'reportDraftLoadError';
    } finally {
      if (mounted) setState(() => _isLoadingDraft = false);
    }
  }

  Future<bool> _saveDraft() async {
    if (_isBusy) return false;
    FocusScope.of(context).unfocus();
    final draft = _currentDraft;
    if (draft.isEmpty) {
      _showDraftFeedback('reportDraftEmpty');
      return false;
    }
    setState(() => _isSavingDraft = true);
    try {
      await widget.draftStore!.save(widget.reporter.id, draft);
      if (!mounted) return false;
      setState(() {
        _savedDraft = draft;
        _hasSavedDraft = true;
        _draftNotice = null;
      });
      _showDraftFeedback('reportDraftSaved');
      return true;
    } catch (_) {
      if (mounted) _showDraftFeedback('reportDraftSaveError');
      return false;
    } finally {
      if (mounted) setState(() => _isSavingDraft = false);
    }
  }

  Future<void> _deleteDraft() async {
    if (_isBusy) return;
    setState(() => _isSavingDraft = true);
    try {
      await widget.draftStore!.delete(widget.reporter.id);
      if (!mounted) return;
      setState(() {
        _savedDraft = null;
        _hasSavedDraft = false;
        _draftNotice = null;
      });
      _showDraftFeedback('reportDraftDeleted');
    } catch (_) {
      if (mounted) _showDraftFeedback('reportDraftSaveError');
    } finally {
      if (mounted) setState(() => _isSavingDraft = false);
    }
  }

  Future<void> _requestExit() async {
    if (_isBusy || _isConfirmingExit) return;
    if (!_hasUnsavedChanges) {
      Navigator.pop(context);
      return;
    }
    FocusScope.of(context).unfocus();
    final strings = AppLocalizations.of(context);
    final canSaveDraft = widget.draftStore != null && !_currentDraft.isEmpty;
    _isConfirmingExit = true;
    final choice = await showModalBottomSheet<_LeaveReportChoice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 440),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        const actionTextStyle = TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
        );
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  strings.t('unsavedReportChanges'),
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  strings.t(
                    canSaveDraft
                        ? 'saveOrDiscardReportHelp'
                        : 'unsavedReportHelp',
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                if (canSaveDraft) ...[
                  FilledButton(
                    onPressed: () =>
                        Navigator.pop(sheetContext, _LeaveReportChoice.save),
                    child: Text(
                      strings.t('saveReportDraftAndLeave'),
                      style: actionTextStyle,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                OutlinedButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: Text(
                    strings.t('keepEditingReport'),
                    style: actionTextStyle,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () =>
                      Navigator.pop(sheetContext, _LeaveReportChoice.discard),
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  child: Text(
                    strings.t('discardReportChanges'),
                    style: actionTextStyle,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    _isConfirmingExit = false;
    if (!mounted || choice == null) return;
    if (choice == _LeaveReportChoice.save && !await _saveDraft()) return;
    if (mounted) Navigator.pop(context);
  }

  void _showDraftFeedback(String messageKey) {
    final strings = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(strings.t(messageKey))));
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationDetailsController.dispose();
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
        setState(() => _photoError = 'reportImageTooLarge');
        return;
      }
      final extension = image.name.split('.').last.toLowerCase();
      if (!{'jpg', 'jpeg', 'png', 'webp'}.contains(extension)) {
        setState(() => _photoError = 'reportPhotoFormat');
        return;
      }
      setState(() {
        _evidenceBytes = bytes;
        _evidenceExtension = extension;
        _photoError = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _photoError = 'reportPhotoError');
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

  bool get _isOtherLocation =>
      _selectedLocation == ReportLocationField.otherLocation;

  String _locationWithDetails(String details) {
    if (_isOtherLocation) return details.trim();
    return [
      _selectedLocation ?? '',
      details.trim(),
    ].where((part) => part.isNotEmpty).join(' — ');
  }

  String? _validateText(
    String? value,
    AppLocalizations strings, {
    required int min,
    required int max,
    required String requiredMessage,
  }) {
    final length = (value ?? '').trim().runes.length;
    if (length == 0) return strings.t(requiredMessage);
    if (length < min || length > max) {
      return strings.t('reportTextLength', {'min': '$min', 'max': '$max'});
    }
    return null;
  }

  Future<void> _submitReport() async {
    if (_isBusy) return;
    FocusScope.of(context).unfocus();
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      setState(() => _validateOnEdit = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final field = invalid.first;
        if (field.mounted) {
          Scrollable.ensureVisible(
            field.context,
            alignment: 0.2,
            duration: const Duration(milliseconds: 250),
          );
        }
      });
      return;
    }
    setState(() {
      _isSubmitting = true;
      _submitError = null;
      _reportingSuspension = null;
    });
    try {
      final report = await widget.reportRepository.createReport(
        reporter: widget.reporter,
        title: _titleController.text.trim(),
        location: _locationWithDetails(_locationDetailsController.text),
        category: _selectedCategory!,
        description: _descriptionController.text.trim(),
        evidenceBytes: _evidenceBytes,
        evidenceExtension: _evidenceExtension,
      );
      if (_hasSavedDraft) {
        try {
          await widget.draftStore!.delete(widget.reporter.id);
        } catch (_) {
          if (mounted) {
            final strings = AppLocalizations.of(context);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(strings.t('reportDraftCleanupError'))),
            );
          }
        }
      }
      if (mounted) Navigator.pop(context, report);
    } on ReportingSuspendedException catch (error) {
      if (mounted) setState(() => _reportingSuspension = error);
    } on ReportEvidenceUploadException {
      if (mounted) setState(() => _photoError = 'reportPhotoUploadError');
    } on ReportConnectionException {
      if (mounted) {
        setState(() => _submitError = 'reportSubmitConnectionError');
      }
    } on ReportRepositoryException {
      if (mounted) {
        setState(() => _submitError = 'reportSubmitRejected');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _submitError = 'reportSubmitConnectionError');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    if (_isLoadingDraft) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return PopScope<Object?>(
      canPop: !_isBusy && !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _requestExit();
      },
      child: Scaffold(
        body: SafeArea(
          child: Form(
            key: _formKey,
            autovalidateMode: _validateOnEdit
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    key: const Key('create-report-back-button'),
                    onPressed: _isBusy ? null : _requestExit,
                    tooltip: strings.back,
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 20,
                    ),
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
                if (_draftNotice != null) ...[
                  Semantics(
                    liveRegion: true,
                    child: Text(strings.t(_draftNotice!)),
                  ),
                  const SizedBox(height: 12),
                ],
                AbsorbPointer(
                  absorbing: _isBusy,
                  child: Column(
                    children: [
                      _ReportTextField(
                        key: const Key('report-title'),
                        controller: _titleController,
                        onChanged: (_) => setState(() {}),
                        hintText: strings.t('problemTitle'),
                        validator: (value) => _validateText(
                          value,
                          strings,
                          min: 3,
                          max: 120,
                          requiredMessage: 'enterProblemTitle',
                        ),
                      ),
                      const SizedBox(height: 14),
                      ReportLocationField(
                        key: const Key('report-location'),
                        value: _selectedLocation,
                        onChanged: (value) =>
                            setState(() => _selectedLocation = value),
                      ),
                      const SizedBox(height: 14),
                      _ReportTextField(
                        key: const Key('report-location-details'),
                        controller: _locationDetailsController,
                        onChanged: (_) => setState(() {}),
                        hintText: strings.t(
                          _isOtherLocation
                              ? 'otherLocationExample'
                              : 'locationDetailsExample',
                        ),
                        labelText: strings.t(
                          _isOtherLocation
                              ? 'locationDetailsRequired'
                              : 'locationDetailsOptional',
                        ),
                        validator: (value) {
                          if (_isOtherLocation) {
                            return _validateText(
                              value,
                              strings,
                              min: 2,
                              max: 120,
                              requiredMessage: 'enterOtherLocation',
                            );
                          }
                          return _locationWithDetails(value ?? '')
                                      .runes
                                      .length >
                                  120
                              ? strings.t('reportLocationLength')
                              : null;
                        },
                      ),
                      const SizedBox(height: 14),
                      _ReportDropdown(
                        value: _selectedCategory,
                        hint: strings.t('category'),
                        values: _categories,
                        label: strings.dataLabel,
                        onChanged: (value) =>
                            setState(() => _selectedCategory = value),
                        validator: (value) =>
                            value == null ? strings.t('selectCategory') : null,
                      ),
                      const SizedBox(height: 14),
                      _ReportTextField(
                        key: const Key('report-description'),
                        controller: _descriptionController,
                        onChanged: (_) => setState(() {}),
                        hintText: strings.t('description'),
                        minLines: 5,
                        maxLines: 7,
                        validator: (value) => _validateText(
                          value,
                          strings,
                          min: 5,
                          max: 2000,
                          requiredMessage: 'describeProblem',
                        ),
                      ),
                      const SizedBox(height: 16),
                      InkWell(
                        key: const Key('add-report-photo'),
                        onTap: _isBusy ? null : _showPhotoOptions,
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: colors.outline,
                              width: 1.2,
                            ),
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
                                    : Image.memory(
                                        _evidenceBytes!,
                                        fit: BoxFit.cover,
                                      ),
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
                                    _photoError = null;
                                  }),
                                  icon: const Icon(Icons.close_rounded),
                                ),
                            ],
                          ),
                        ),
                      ),
                      if (_photoError != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              strings.t(_photoError!),
                              style: TextStyle(color: colors.error),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (_submitError != null) ...[
                  const SizedBox(height: 14),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      strings.t(_submitError!),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.error),
                    ),
                  ),
                ],
                if (_reportingSuspension case final suspension?) ...[
                  const SizedBox(height: 14),
                  Text(switch (suspension.until) {
                    final end? => strings.t('reportingPausedUntil', {
                      'date': formatReportingDate(context, end),
                    }),
                    null => strings.t('suspensionStarted'),
                  }),
                  TextButton(
                    onPressed: () => openReportingStatus(
                      context,
                      widget.reporter,
                      widget.reportRepository,
                    ),
                    child: Text(strings.t('reportingStatus')),
                  ),
                ],
                const SizedBox(height: 34),
                ElevatedButton(
                  onPressed: _isBusy ? null : _submitReport,
                  child: _isSubmitting
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(strings.t('submitReport')),
                ),
                if (widget.draftStore != null) ...[
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _isBusy ? null : _saveDraft,
                    child: Text(strings.t('saveReportDraft')),
                  ),
                  if (_hasSavedDraft)
                    TextButton(
                      onPressed: _isBusy ? null : _deleteDraft,
                      child: Text(strings.t('deleteReportDraft')),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReportTextField extends StatelessWidget {
  const _ReportTextField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.validator,
    required this.onChanged,
    this.labelText,
    this.minLines = 1,
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final String hintText;
  final String? labelText;
  final FormFieldValidator<String> validator;
  final ValueChanged<String> onChanged;
  final int minLines;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      onChanged: onChanged,
      minLines: minLines,
      maxLines: maxLines,
      validator: validator,
      decoration: InputDecoration(
        hintText: hintText,
        labelText: labelText,
        errorMaxLines: 3,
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
