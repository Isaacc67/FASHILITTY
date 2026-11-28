import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

class AuthPageScaffold extends StatelessWidget {
  const AuthPageScaffold({
    required this.title,
    required this.child,
    super.key,
    this.subtitle,
    this.showCloseButton = true,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final bool showCloseButton;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 48,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (showCloseButton)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                          onPressed: () => Navigator.maybePop(context),
                          tooltip: AppLocalizations.of(context).close,
                          icon: const Icon(Icons.close_rounded, size: 20),
                          color: Theme.of(context).colorScheme.primary,
                          padding: const EdgeInsets.all(14),
                          style: IconButton.styleFrom(
                            side: BorderSide(
                              color: Theme.of(context).colorScheme.outline,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    SizedBox(height: showCloseButton ? 28 : 8),
                    Text(
                      title,
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        subtitle!,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                    const SizedBox(height: 38),
                    child,
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
