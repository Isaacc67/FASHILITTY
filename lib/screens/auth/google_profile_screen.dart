import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../services/auth/auth_repository.dart';
import '../../utils/auth_validators.dart';
import '../../widgets/auth/auth_error_banner.dart';
import '../../widgets/auth/auth_page_scaffold.dart';
import '../../widgets/auth/auth_scope.dart';
import '../../widgets/auth/auth_text_field.dart';

class GoogleProfileScreen extends StatefulWidget {
  const GoogleProfileScreen({super.key});

  @override
  State<GoogleProfileScreen> createState() => _GoogleProfileScreenState();
}

class _GoogleProfileScreenState extends State<GoogleProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _id = TextEditingController();
  late final _name = TextEditingController(
    text: AuthScope.read(context).googleProfileName?.trim().toUpperCase(),
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _id.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    await _run(
      (auth) =>
          auth.completeGoogleProfile(fullName: _name.text, studentId: _id.text),
    );
  }

  Future<void> _run(Future<void> Function(AuthRepository) action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action(AuthScope.read(context));
    } on AuthException catch (error) {
      if (mounted) {
        setState(
          () =>
              _error = AppLocalizations.of(context).errorMessage(error.message),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return AuthPageScaffold(
      title: strings.t('googleProfileTitle'),
      subtitle: strings.t('googleProfileSubtitle'),
      showCloseButton: false,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthTextField(
              label: strings.t('fullName'),
              controller: _name,
              uppercase: true,
              textInputAction: TextInputAction.next,
              validator: (value) => (value?.trim().isEmpty ?? true)
                  ? strings.t('enterFullName')
                  : null,
            ),
            const SizedBox(height: 16),
            AuthTextField(
              label: strings.t('signupStudentId'),
              controller: _id,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _save(),
              validator: (value) => AuthValidators.studentId(value, strings),
            ),
            if (_error case final message?) ...[
              const SizedBox(height: 16),
              AuthErrorBanner(
                message: message,
                onDismissed: () => setState(() => _error = null),
              ),
            ],
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _busy ? null : _save,
              child: Text(strings.t('save')),
            ),
            TextButton(
              onPressed: _busy ? null : () => _run((auth) => auth.signOut()),
              child: Text(strings.t('logout')),
            ),
          ],
        ),
      ),
    );
  }
}
