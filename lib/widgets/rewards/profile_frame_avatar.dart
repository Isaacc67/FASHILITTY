import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../profile/profile_avatar.dart';

class ProfileFrameAvatar extends StatelessWidget {
  const ProfileFrameAvatar({
    required this.fullName,
    required this.avatarPath,
    required this.frameId,
    super.key,
    this.radius = 35,
  });

  final String fullName;
  final String? avatarPath;
  final String frameId;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (frameId == 'none') {
      return ProfileAvatar(
        fullName: fullName,
        avatarPath: avatarPath,
        radius: radius,
      );
    }
    final padding = radius * 0.2 + 4;
    return CustomPaint(
      painter: _ProfileFramePainter(
        frameId: frameId,
        colorScheme: Theme.of(context).colorScheme,
      ),
      child: Padding(
        padding: EdgeInsets.all(padding),
        child: ProfileAvatar(
          fullName: fullName,
          avatarPath: avatarPath,
          radius: radius,
        ),
      ),
    );
  }
}

class _ProfileFramePainter extends CustomPainter {
  const _ProfileFramePainter({
    required this.frameId,
    required this.colorScheme,
  });

  final String frameId;
  final ColorScheme colorScheme;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2 - 4;
    final colors = switch (frameId) {
      'contributor' => [const Color(0xFF4E9D3A), const Color(0xFFA8ED79)],
      'champion' => [const Color(0xFF7B8794), const Color(0xFFE8EEF3)],
      'hero' => [const Color(0xFFD69A12), const Color(0xFFFFDC68)],
      _ => [colorScheme.primary, colorScheme.secondary],
    };
    final outer = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..shader = SweepGradient(colors: colors)
          .createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius - 2, outer);
    canvas.drawCircle(
      center,
      radius - 8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = colors.first.withValues(alpha: 0.65),
    );

    if (frameId == 'contributor') {
      _drawOrbitDots(canvas, center, radius, colors.first, 10, 2.8);
    } else if (frameId == 'champion') {
      _drawOrbitDots(canvas, center, radius, colors.first, 8, 3.4);
    } else if (frameId == 'hero') {
      for (var index = 0; index < 12; index++) {
        final angle = index * math.pi * 2 / 12;
        final start =
            center + Offset(math.cos(angle), math.sin(angle)) * radius;
        final end =
            center + Offset(math.cos(angle), math.sin(angle)) * (radius + 4);
        canvas.drawLine(
          start,
          end,
          Paint()
            ..color = colors.first
            ..strokeWidth = 2.4
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  void _drawOrbitDots(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    int count,
    double dotRadius,
  ) {
    for (var index = 0; index < count; index++) {
      final angle = index * math.pi * 2 / count;
      final position =
          center + Offset(math.cos(angle), math.sin(angle)) * (radius - 2);
      canvas.drawCircle(position, dotRadius, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_ProfileFramePainter oldDelegate) {
    return oldDelegate.frameId != frameId ||
        oldDelegate.colorScheme != colorScheme;
  }
}
