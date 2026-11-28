import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner({required this.message, super.key, this.onDismissed});

  final String message;
  final VoidCallback? onDismissed;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('auth-error-banner'),
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F0),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE8A09A)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Color(0xFF9F2D26),
            size: 21,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Color(0xFF7D231E),
                fontSize: 14,
                height: 1.35,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (onDismissed != null)
            Semantics(
              button: true,
              label: AppLocalizations.of(context).t('dismissError'),
              child: InkResponse(
                onTap: onDismissed,
                radius: 18,
                child: const SizedBox.square(
                  dimension: 30,
                  child: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: Color(0xFF7D231E),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
