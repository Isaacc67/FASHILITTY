import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

class PasswordStrengthIndicator extends StatelessWidget {
  const PasswordStrengthIndicator({required this.password, super.key});

  final String password;

  @override
  Widget build(BuildContext context) {
    if (password.isEmpty) return const SizedBox.shrink();

    final strength = PasswordStrength.evaluate(password);
    final displayColor = Theme.of(context).brightness == Brightness.dark
        ? Color.lerp(strength.color, Colors.white, 0.35)!
        : strength.color;
    final label = AppLocalizations.of(context).t(switch (strength.level) {
      1 => 'weak',
      2 => 'fair',
      3 => 'good',
      _ => 'strong',
    });
    return Column(
      key: const Key('password-strength-indicator'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 9),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            value: strength.level / 4,
            minHeight: 7,
            backgroundColor: const Color(0xFFE6ECE3),
            valueColor: AlwaysStoppedAnimation(displayColor),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          textAlign: TextAlign.right,
          style: TextStyle(
            color: displayColor,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class PasswordStrength {
  const PasswordStrength._(this.level, this.label, this.color);

  final int level;
  final String label;
  final Color color;

  static PasswordStrength evaluate(String password) {
    var score = 1;
    if (password.length >= 8) score++;
    if (RegExp(r'[a-z]').hasMatch(password) &&
        RegExp(r'[A-Z]').hasMatch(password)) {
      score++;
    }
    if (RegExp(r'\d').hasMatch(password) &&
        (RegExp(r'[^A-Za-z0-9]').hasMatch(password) || password.length >= 12)) {
      score++;
    }

    return switch (score.clamp(1, 4)) {
      1 => const PasswordStrength._(1, 'Weak', Color(0xFFB8E3AE)),
      2 => const PasswordStrength._(2, 'Fair', Color(0xFF7CCB6D)),
      3 => const PasswordStrength._(3, 'Good', Color(0xFF429B3A)),
      _ => const PasswordStrength._(4, 'Strong', Color(0xFF185D25)),
    };
  }
}
