import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../services/auth/auth_repository.dart';
import '../../utils/auth_validators.dart';
import '../../widgets/auth/auth_error_banner.dart';
import '../../widgets/auth/auth_page_scaffold.dart';
import '../../widgets/auth/auth_scope.dart';
import '../../widgets/auth/auth_text_field.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _isSubmitting = false;
  String? _formError;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isSubmitting = true;
      _formError = null;
    });

    try {
      await AuthScope.read(context)
          .requestPasswordReset(email: _emailController.text);
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      final strings = AppLocalizations.of(context);
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.mark_email_read_outlined, size: 40),
          title: Text(strings.t('checkEmail')),
          content: Text(strings.t('resetEmailSent')),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(strings.t('backToLogin')),
            ),
          ],
        ),
      );
      if (mounted) Navigator.pop(context);
    } on AuthException catch (error) {
      if (mounted) {
        setState(() {
          _formError = AppLocalizations.of(context).errorMessage(error.message);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _formError = AppLocalizations.of(context).t('resetRequestError');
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
      title: strings.t('forgotPassword'),
      subtitle: strings.t('forgotSubtitle'),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthTextField(
              label: strings.t('emailAddress'),
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              validator: (value) => AuthValidators.email(value, strings),
              onFieldSubmitted: (_) => _submit(),
              onChanged: (_) {
                if (_formError != null) setState(() => _formError = null);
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
                  : Text(strings.t('sendResetLink')),
            ),
          ],
        ),
      ),
    );
  }
}
