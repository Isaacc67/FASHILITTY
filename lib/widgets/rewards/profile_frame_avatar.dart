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
    final extent = math.min(size.width, size.height) / 2;
    final radius = extent * .83;
    final colors = switch (frameId) {
      'contributor' => [
        const Color(0xFF176354),
        const Color(0xFF9FF0CB),
        const Color(0xFF287A65),
      ],
      'champion' => [
        const Color(0xFF445EA1),
        const Color(0xFFD2DDFF),
        const Color(0xFF657FCE),
      ],
      'hero' => [
        const Color(0xFF9A581F),
        const Color(0xFFFFE6A1),
        const Color(0xFFD38B37),
      ],
      _ => [
        const Color(0xFF467631),
        const Color(0xFFDAF5A8),
        const Color(0xFF78A747),
      ],
    };
    final ring = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = extent * .21
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(ring),
    );
    canvas.drawCircle(
      center,
      radius + extent * .13,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = colors.last,
    );

    final ornaments = switch (frameId) {
      'hero' => 8,
      'champion' => 4,
      'contributor' => 4,
      _ => 2,
    };
    for (var index = 0; index < ornaments; index++) {
      final angle = -math.pi / 2 + index * 2 * math.pi / ornaments;
      final point = center + Offset(math.cos(angle), math.sin(angle)) * radius;
      final size = extent * (frameId == 'hero' && index.isEven ? .17 : .12);
      final ornament = Path()
        ..moveTo(point.dx, point.dy - size)
        ..lineTo(point.dx + size * .8, point.dy)
        ..lineTo(point.dx, point.dy + size)
        ..lineTo(point.dx - size * .8, point.dy)
        ..close();
      canvas.drawPath(ornament, Paint()..color = colors[1]);
      canvas.drawPath(
        ornament,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Color.lerp(colors.first, colorScheme.onSurface, .25)!,
      );
    }
  }

  @override
  bool shouldRepaint(_ProfileFramePainter oldDelegate) {
    return oldDelegate.frameId != frameId ||
        oldDelegate.colorScheme != colorScheme;
  }
}
