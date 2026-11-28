import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../settings/app_settings_controller.dart';
import '../widgets/settings/settings_scope.dart';

class LanguageAppearanceScreen extends StatelessWidget {
  const LanguageAppearanceScreen({super.key});

  String _languageLabel(AppLanguage language) => switch (language) {
    AppLanguage.english => 'English',
    AppLanguage.malay => 'Bahasa Melayu',
    AppLanguage.chinese => '中文',
  };

  void _showLanguageSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const _LanguageSheet(),
    );
  }

  void _showAppearanceSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const _AppearanceSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.watch(context);
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: ListView(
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
              strings.languageAndAppearance,
              style: Theme.of(context).textTheme.displaySmall,
            ),
            const SizedBox(height: 38),
            _SettingsRow(
              icon: Icons.chat_bubble_outline_rounded,
              title: strings.language,
              subtitle: _languageLabel(settings.language),
              onTap: () => _showLanguageSheet(context),
            ),
            const SizedBox(height: 18),
            _SettingsRow(
              icon: settings.themeMode == ThemeMode.dark
                  ? Icons.dark_mode_outlined
                  : Icons.light_mode_outlined,
              title: strings.appearance,
              subtitle: settings.themeMode == ThemeMode.dark
                  ? strings.dark
                  : strings.light,
              onTap: () => _showAppearanceSheet(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.outline, width: 1.2),
                ),
                child: Icon(icon, size: 24, color: colors.onSurface),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(fontSize: 14),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 30,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageSheet extends StatelessWidget {
  const _LanguageSheet();

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.watch(context);
    final strings = AppLocalizations.of(context);
    return _PreferenceSheet(
      title: strings.language,
      children: [
        _RadioOption(
          label: 'English',
          selected: settings.language == AppLanguage.english,
          onTap: () => settings.setLanguage(AppLanguage.english),
        ),
        _RadioOption(
          label: 'Bahasa Melayu',
          selected: settings.language == AppLanguage.malay,
          onTap: () => settings.setLanguage(AppLanguage.malay),
        ),
        _RadioOption(
          label: '中文',
          selected: settings.language == AppLanguage.chinese,
          onTap: () => settings.setLanguage(AppLanguage.chinese),
        ),
      ],
    );
  }
}

class _AppearanceSheet extends StatelessWidget {
  const _AppearanceSheet();

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.watch(context);
    final strings = AppLocalizations.of(context);
    return _PreferenceSheet(
      title: strings.appearance,
      children: [
        _RadioOption(
          label: strings.light,
          selected: settings.themeMode == ThemeMode.light,
          onTap: () => settings.setThemeMode(ThemeMode.light),
        ),
        _RadioOption(
          label: strings.dark,
          selected: settings.themeMode == ThemeMode.dark,
          onTap: () => settings.setThemeMode(ThemeMode.dark),
        ),
      ],
    );
  }
}

class _PreferenceSheet extends StatelessWidget {
  const _PreferenceSheet({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const closeButtonSize = 30.0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                key: const Key('close-preference-sheet'),
                onPressed: () => Navigator.pop(context),
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: const Icon(Icons.close_rounded, size: 18),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: closeButtonSize,
                  height: closeButtonSize,
                ),
                style: IconButton.styleFrom(
                  minimumSize: Size.zero,
                  fixedSize: const Size.square(closeButtonSize),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor:
                      Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF3A3A3A)
                      : const Color(0xFFE7E7E7),
                  foregroundColor:
                      Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFFFFFFFF)
                      : const Color(0xFF666666),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          ...children,
        ],
      ),
    );
  }
}

class _RadioOption extends StatelessWidget {
  const _RadioOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? colors.primary : colors.outline,
                  width: 2,
                ),
              ),
              padding: const EdgeInsets.all(4),
              child: selected
                  ? DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.primary,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
