import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../services/auth/auth_repository.dart';
import 'auth_error_banner.dart';
import 'auth_scope.dart';

class GoogleAuthButton extends StatefulWidget {
  const GoogleAuthButton({this.enabled = true, super.key});

  final bool enabled;

  @override
  State<GoogleAuthButton> createState() => _GoogleAuthButtonState();
}

class _GoogleAuthButtonState extends State<GoogleAuthButton> {
  bool _launching = false;
  bool _requested = false;
  String? _launchErrorKey;

  Future<void> _launch() async {
    setState(() {
      _launching = true;
      _requested = true;
      _launchErrorKey = null;
    });
    try {
      await AuthScope.read(context).signInWithGoogle();
    } on AuthException catch (error) {
      if (mounted) setState(() => _launchErrorKey = error.message);
    } finally {
      if (mounted) setState(() => _launching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final auth = AuthScope.watch(context);
    final errorKey =
        _launchErrorKey ?? (_requested ? auth.googleSignInErrorKey : null);
    if (_requested && (auth.currentUser != null || auth.needsGoogleProfile)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
      });
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: _launching || !widget.enabled ? null : _launch,
          icon: Image.asset(
            'assets/icon/google.png',
            width: 18,
            height: 18,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          ),
          label: Text(strings.t('continueGoogle')),
        ),
        if (errorKey != null) ...[
          const SizedBox(height: 12),
          AuthErrorBanner(
            message: strings.t(errorKey),
            onDismissed: () {
              setState(() {
                _launchErrorKey = null;
                _requested = false;
              });
            },
          ),
        ],
      ],
    );
  }
}
