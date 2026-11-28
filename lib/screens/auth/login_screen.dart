import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../services/auth/auth_repository.dart';
import '../../utils/auth_validators.dart';
import '../../widgets/auth/auth_error_banner.dart';
import '../../widgets/auth/auth_page_scaffold.dart';
import '../../widgets/auth/auth_scope.dart';
import '../../widgets/auth/auth_text_field.dart';
import '../../widgets/auth/google_auth_button.dart';
import 'forgot_password_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _idController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _hidePassword = true;
  bool _isSubmitting = false;
  String? _formError;

  @override
  void dispose() {
    _idController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _formError = null;
      _isSubmitting = true;
    });

    try {
      await AuthScope.read(context).signIn(
        institutionalId: _idController.text,
        password: _passwordController.text,
      );
      if (!mounted) return;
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
          _formError = AppLocalizations.of(context).t('loginGenericError');
        });
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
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
      title: strings.t('login'),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthTextField(
              label: strings.t('userId'),
              controller: _idController,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.next,
              validator: (value) =>
                  AuthValidators.institutionalId(value, strings),
              onChanged: _clearFormError,
            ),
            const SizedBox(height: 14),
            AuthTextField(
              label: strings.t('password'),
              controller: _passwordController,
              obscureText: _hidePassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              onChanged: _clearFormError,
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
                  return strings.t('enterPassword');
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
                  : Text(strings.t('login')),
            ),
            Align(
              child: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ForgotPasswordScreen(),
                  ),
                ),
                child: Text(
                  strings.t('cantLogin'),
                  style: TextStyle(decoration: TextDecoration.underline),
                ),
              ),
            ),
            const SizedBox(height: 10),
            _OrDivider(label: strings.t('or')),
            const SizedBox(height: 18),
            GoogleAuthButton(
              onPressed: () =>
                  _showPreviewMessage(strings.t('googleLoginPreview')),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}
