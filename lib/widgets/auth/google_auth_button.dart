import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

class GoogleAuthButton extends StatelessWidget {
  const GoogleAuthButton({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Text(
        'G',
        style: TextStyle(
          color: Color(0xFF4285F4),
          fontSize: 21,
          fontWeight: FontWeight.w800,
        ),
      ),
      label: Text(strings.t('continueGoogle')),
    );
  }
}
