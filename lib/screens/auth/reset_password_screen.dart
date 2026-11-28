import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../services/auth/auth_repository.dart';
import '../../widgets/auth/auth_error_banner.dart';
import '../../widgets/auth/auth_page_scaffold.dart';
import '../../widgets/auth/auth_scope.dart';
import '../../widgets/auth/auth_text_field.dart';
import '../../widgets/auth/password_strength_indicator.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _hidePassword = true;
  bool _hideConfirmPassword = true;
  bool _isSubmitting = false;
  String _password = '';
  String? _formError;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isSubmitting = true;
      _formError = null;
    });

    final authRepository = AuthScope.read(context);
    try {
      await authRepository.updatePassword(
        newPassword: _passwordController.text,
      );
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      final strings = AppLocalizations.of(context);
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.check_circle_outline_rounded, size: 40),
          title: Text(strings.t('passwordUpdated')),
          content: Text(strings.t('passwordUpdatedMessage')),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(strings.t('returnToLogin')),
            ),
          ],
        ),
      );
      await authRepository.signOut();
    } on AuthException catch (error) {
      if (mounted) {
        setState(() {
          _formError = AppLocalizations.of(context).errorMessage(error.message);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _formError = AppLocalizations.of(context).t('updatePasswordError');
        });
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return AuthPageScaffold(
      title: strings.t('createNewPassword'),
      subtitle: strings.t('newPasswordSubtitle'),
      showCloseButton: false,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthTextField(
              label: strings.t('newPassword'),
              controller: _passwordController,
              obscureText: _hidePassword,
              textInputAction: TextInputAction.next,
              onChanged: (value) {
                setState(() {
                  _password = value;
                  _formError = null;
                });
              },
              suffixIcon: IconButton(
                onPressed: () => setState(() => _hidePassword = !_hidePassword),
                tooltip: _hidePassword
                    ? strings.t('showPassword')
                    : strings.t('hidePassword'),
                icon: Icon(
                  _hidePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return strings.t('createPassword');
                }
                if (value.length < 8) return strings.t('passwordMinimum');
                return null;
              },
            ),
            PasswordStrengthIndicator(password: _password),
            const SizedBox(height: 18),
            AuthTextField(
              label: strings.t('confirmNewPassword'),
              controller: _confirmPasswordController,
              obscureText: _hideConfirmPassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              onChanged: (_) {
                if (_formError != null) setState(() => _formError = null);
              },
              suffixIcon: IconButton(
                onPressed: () => setState(
                  () => _hideConfirmPassword = !_hideConfirmPassword,
                ),
                tooltip: _hideConfirmPassword
                    ? strings.t('showPassword')
                    : strings.t('hidePassword'),
                icon: Icon(
                  _hideConfirmPassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return strings.t('confirmYourNewPassword');
                }
                if (value != _passwordController.text) {
                  return strings.t('passwordsMismatch');
                }
                return null;
              },
            ),
            if (_formError != null) ...[
              const SizedBox(height: 16),
              AuthErrorBanner(
                message: _formError!,
                onDismissed: () => setState(() => _formError = null),
              ),
            ],
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isSubmitting ? null : _submit,
              child: _isSubmitting
                  ? const SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : Text(strings.t('updatePassword')),
            ),
          ],
        ),
      ),
    );
  }
}
