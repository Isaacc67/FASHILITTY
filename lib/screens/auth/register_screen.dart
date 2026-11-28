import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../services/auth/auth_repository.dart';
import '../../utils/auth_validators.dart';
import '../../widgets/auth/auth_error_banner.dart';
import '../../widgets/auth/auth_page_scaffold.dart';
import '../../widgets/auth/auth_scope.dart';
import '../../widgets/auth/auth_text_field.dart';
import '../../widgets/auth/google_auth_button.dart';
import '../../widgets/auth/password_strength_indicator.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _idController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _hidePassword = true;
  bool _hideConfirmPassword = true;
  bool _isSubmitting = false;
  String _password = '';
  String? _formError;

  @override
  void dispose() {
    _nameController.dispose();
    _idController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _formError = null;
      _isSubmitting = true;
    });

    try {
      final user = await AuthScope.read(context).register(
        fullName: _nameController.text,
        institutionalId: _idController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );
      if (!mounted) return;
      if (user == null) {
        setState(() => _isSubmitting = false);
        await _showEmailConfirmationDialog();
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
        return;
      }
      Navigator.popUntil(context, (route) => route.isFirst);
    } on AuthException catch (error) {
      if (mounted) {
        setState(() {
          _formError = AppLocalizations.of(context).errorMessage(error.message);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _formError = AppLocalizations.of(context).t('registerGenericError');
        });
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _showEmailConfirmationDialog() {
    final strings = AppLocalizations.of(context);
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.mark_email_read_outlined, size: 40),
        title: Text(strings.t('checkEmail')),
        content: Text(strings.t('confirmationSent')),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(strings.t('continueToLogin')),
          ),
        ],
      ),
    );
  }

  void _clearFormError(String _) {
    if (_formError != null) setState(() => _formError = null);
  }

  void _showPreviewMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return AuthPageScaffold(
      title: strings.t('createAccount'),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GoogleAuthButton(
              onPressed: () =>
                  _showPreviewMessage(strings.t('googleRegisterPreview')),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Text(
                    strings.t('registerEmailDivider'),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 26),
            AuthTextField(
              label: strings.t('fullName'),
              controller: _nameController,
              hintText: strings.t('recordNameHint'),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              onChanged: _clearFormError,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return strings.t('enterFullName');
                }
                return null;
              },
            ),
            const SizedBox(height: 22),
            AuthTextField(
              label: strings.t('studentStaffId'),
              controller: _idController,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.next,
              validator: (value) =>
                  AuthValidators.institutionalId(value, strings),
              onChanged: _clearFormError,
            ),
            const SizedBox(height: 22),
            AuthTextField(
              label: strings.t('emailAddress'),
              controller: _emailController,
              hintText: 'name@example.com',
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: (value) => AuthValidators.email(value, strings),
              onChanged: _clearFormError,
            ),
            const SizedBox(height: 22),
            AuthTextField(
              label: strings.t('password'),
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
            const SizedBox(height: 22),
            AuthTextField(
              label: strings.t('confirmPassword'),
              controller: _confirmPasswordController,
              obscureText: _hideConfirmPassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              onChanged: _clearFormError,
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
                  return strings.t('confirmYourPassword');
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
                  : Text(strings.t('createAccount')),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  strings.t('alreadyRegistered'),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                TextButton(
                  onPressed: () => Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  ),
                  child: Text(strings.t('login')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
