import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import '../services/auth/auth_repository.dart';
import '../widgets/auth/auth_error_banner.dart';
import '../widgets/auth/auth_scope.dart';
import '../widgets/auth/auth_text_field.dart';
import '../widgets/profile/profile_avatar.dart';
import 'profile_photo_crop_screen.dart';

class EditProfileScreen extends StatefulWidget {
  EditProfileScreen({required this.user, super.key, ImagePicker? imagePicker})
    : imagePicker = imagePicker ?? ImagePicker();

  final AppUser user;
  final ImagePicker imagePicker;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  Uint8List? _selectedImageBytes;
  bool _isPickingPhoto = false;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user.fullName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_isPickingPhoto || _isSaving) return;
    setState(() => _isPickingPhoto = true);
    try {
      final image = await widget.imagePicker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1200,
        maxHeight: 1200,
        requestFullMetadata: false,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final ui.Image decoded;
      try {
        decoded = (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
      Uint8List? cropped;
      try {
        if (!mounted) return;
        final route = MaterialPageRoute<Uint8List>(
          builder: (_) => ProfilePhotoCropScreen(image: decoded),
        );
        cropped = await Navigator.of(context).push(route);
        await route.completed;
      } finally {
        decoded.dispose();
      }
      if (!mounted || cropped == null) return;
      setState(() {
        _selectedImageBytes = cropped;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = AppLocalizations.of(context).t('profilePhotoError');
        });
      }
    } finally {
      if (mounted) setState(() => _isPickingPhoto = false);
    }
  }

  void _showPhotoSourceSheet() {
    final strings = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              strings.profilePhoto,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            _PhotoSourceTile(
              icon: Icons.photo_camera_outlined,
              label: strings.t('takePhoto'),
              onTap: () async {
                Navigator.pop(sheetContext);
                await _pickImage(ImageSource.camera);
              },
            ),
            _PhotoSourceTile(
              icon: Icons.photo_library_outlined,
              label: strings.t('chooseFromLibrary'),
              onTap: () async {
                Navigator.pop(sheetContext);
                await _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (_isSaving || _isPickingPhoto) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      final updatedUser = await AuthScope.read(context).updateProfile(
        fullName: _nameController.text,
        avatarBytes: _selectedImageBytes,
      );
      if (!mounted) return;
      Navigator.pop(context, updatedUser);
    } on AuthException catch (error) {
      if (mounted) {
        setState(() {
          _error = AppLocalizations.of(context).errorMessage(error.message);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = AppLocalizations.of(context).t('profileUpdateError');
        });
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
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
              const SizedBox(height: 28),
              Text(
                strings.editProfile,
                style: Theme.of(context).textTheme.displaySmall,
              ),
              const SizedBox(height: 34),
              Center(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ProfileAvatar(
                      fullName: _nameController.text,
                      avatarPath: widget.user.avatarPath,
                      previewBytes: _selectedImageBytes,
                      radius: 52,
                    ),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: IconButton.filled(
                        key: const Key('change-profile-photo'),
                        onPressed: _isPickingPhoto || _isSaving
                            ? null
                            : _showPhotoSourceSheet,
                        tooltip: strings.t('changePhoto'),
                        icon: const Icon(Icons.camera_alt_rounded, size: 19),
                        style: IconButton.styleFrom(
                          backgroundColor: colors.primary,
                          foregroundColor: colors.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),
              AuthTextField(
                label: strings.t('fullName'),
                controller: _nameController,
                uppercase: true,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _save(),
                onChanged: (_) {
                  setState(() => _error = null);
                },
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return strings.t('enterFullName');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 22),
              _ReadOnlyField(
                label: strings.t('institutionalId'),
                value: widget.user.institutionalId,
              ),
              const SizedBox(height: 18),
              _ReadOnlyField(
                label: strings.t('emailAddress'),
                value: widget.user.email,
              ),
              const SizedBox(height: 10),
              Text(
                strings.t('readOnlyIdentityHint'),
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(fontSize: 13),
              ),
              if (_error != null) ...[
                const SizedBox(height: 18),
                AuthErrorBanner(
                  message: _error!,
                  onDismissed: () => setState(() => _error = null),
                ),
              ],
              const SizedBox(height: 28),
              ElevatedButton(
                onPressed: _isSaving || _isPickingPhoto ? null : _save,
                child: _isSaving
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : Text(strings.t('saveChanges')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoSourceTile extends StatelessWidget {
  const _PhotoSourceTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(child: Icon(icon)),
      title: Text(label),
      trailing: const Icon(Icons.chevron_right_rounded),
    );
  }
}

class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            value,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
