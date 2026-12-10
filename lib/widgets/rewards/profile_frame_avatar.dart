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

  static const _frameFits = {
    'helper': (
      frameScale: 1.34,
      photoScale: .79,
      photoOffset: Offset(0, -.033),
    ),
    'contributor': (
      frameScale: 1.84,
      photoScale: .77,
      photoOffset: Offset(0, 0.03),
    ),
    'champion': (
      frameScale: 4.00,
      photoScale: .68,
      photoOffset: Offset(0, .003),
    ),
    'hero': (frameScale: 1.34, photoScale: .69, photoOffset: Offset.zero),
  };

  @override
  Widget build(BuildContext context) {
    final fit = _frameFits[frameId];
    if (fit == null) {
      return ProfileAvatar(
        fullName: fullName,
        avatarPath: avatarPath,
        radius: radius,
      );
    }

    return SizedBox.square(
      dimension: radius * 2 * fit.frameScale,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = math.min(constraints.maxWidth, constraints.maxHeight);
          return Stack(
            alignment: Alignment.center,
            children: [
              Transform.translate(
                offset: fit.photoOffset * size,
                child: ProfileAvatar(
                  fullName: fullName,
                  avatarPath: avatarPath,
                  radius: size * fit.photoScale / 2,
                ),
              ),
              Image.asset(
                'assets/profile_frames/$frameId.png',
                width: size,
                height: size,
                fit: BoxFit.contain,
                cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                    .ceil()
                    .clamp(1, 512),
                excludeFromSemantics: true,
              ),
            ],
          );
        },
      ),
    );
  }
}
