import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../services/auth/auth_repository.dart';
import '../widgets/auth/auth_error_banner.dart';
import '../widgets/auth/auth_scope.dart';
import '../widgets/auth/auth_text_field.dart';
import '../widgets/auth/password_strength_indicator.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _hideCurrentPassword = true;
  bool _hideNewPassword = true;
  bool _hideConfirmPassword = true;
  bool _isSubmitting = false;
  String _newPassword = '';
  String? _error;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _clearError([String? _]) {
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      await AuthScope.read(context).changePassword(
        currentPassword: _currentPasswordController.text,
        newPassword: _newPasswordController.text,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } on AuthException catch (error) {
      if (mounted) {
        setState(() {
          _error = AppLocalizations.of(context).errorMessage(error.message);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = AppLocalizations.of(context).t('changePasswordError');
        });
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Widget _visibilityButton({
    required bool hidden,
    required VoidCallback onPressed,
    required AppLocalizations strings,
  }) {
    return IconButton(
      onPressed: onPressed,
      tooltip: hidden ? strings.t('showPassword') : strings.t('hidePassword'),
      icon: Icon(
        hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
      ),
    );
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
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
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
                strings.changePassword,
                style: Theme.of(context).textTheme.displaySmall,
              ),
              const SizedBox(height: 28),
              AuthTextField(
                label: strings.t('currentPassword'),
                controller: _currentPasswordController,
                obscureText: _hideCurrentPassword,
                textInputAction: TextInputAction.next,
                onChanged: _clearError,
                suffixIcon: _visibilityButton(
                  hidden: _hideCurrentPassword,
                  onPressed: () => setState(
                    () => _hideCurrentPassword = !_hideCurrentPassword,
                  ),
                  strings: strings,
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return strings.t('enterCurrentPassword');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 22),
              AuthTextField(
                label: strings.t('newPassword'),
                controller: _newPasswordController,
                obscureText: _hideNewPassword,
                textInputAction: TextInputAction.next,
                onChanged: (value) {
                  setState(() {
                    _newPassword = value;
                    _error = null;
                  });
                },
                suffixIcon: _visibilityButton(
                  hidden: _hideNewPassword,
                  onPressed: () =>
                      setState(() => _hideNewPassword = !_hideNewPassword),
                  strings: strings,
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return strings.t('createPassword');
                  }
                  if (value.length < 8) return strings.t('passwordMinimum');
                  if (value == _currentPasswordController.text) {
                    return strings.t('newPasswordDifferent');
                  }
                  return null;
                },
              ),
              PasswordStrengthIndicator(password: _newPassword),
              const SizedBox(height: 22),
              AuthTextField(
                label: strings.t('confirmNewPassword'),
                controller: _confirmPasswordController,
                obscureText: _hideConfirmPassword,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                onChanged: _clearError,
                suffixIcon: _visibilityButton(
                  hidden: _hideConfirmPassword,
                  onPressed: () => setState(
                    () => _hideConfirmPassword = !_hideConfirmPassword,
                  ),
                  strings: strings,
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return strings.t('confirmYourNewPassword');
                  }
                  if (value != _newPasswordController.text) {
                    return strings.t('passwordsMismatch');
                  }
                  return null;
                },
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
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : Text(strings.changePassword),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
