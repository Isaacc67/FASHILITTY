import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';
import 'login_screen.dart';
import 'register_screen.dart';

class StartScreen extends StatelessWidget {
  const StartScreen({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final logoSize = (MediaQuery.sizeOf(context).height * .35)
        .clamp(0.0, 224.0)
        .toDouble();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Theme(
        data: AppTheme.light,
        child: Scaffold(
          backgroundColor: const Color(0xFFF6F6F6),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 32, 32, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Spacer(flex: 2),
                  Center(
                    child: Image.asset(
                      'assets/icon/tarcare_icon.png',
                      key: const Key('start-logo'),
                      width: logoSize,
                      height: logoSize,
                      semanticLabel: 'FASHILITTY',
                      fit: BoxFit.contain,
                    ),
                  ),
                  Text(
                    strings.t('startTagline'),
                    textAlign: TextAlign.center,
                    style: AppTheme.light.textTheme.bodyLarge,
                  ),
                  const Spacer(flex: 3),
                  ElevatedButton(
                    onPressed: () => _open(context, const LoginScreen()),
                    child: Text(strings.t('login')),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton(
                    onPressed: () => _open(context, const RegisterScreen()),
                    child: Text(strings.t('createAccount')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
