import 'dart:ui';

import 'package:material_ui/material_ui.dart';

class FloatingNavigationShell extends StatelessWidget {
  const FloatingNavigationShell({
    required this.body,
    required this.navigationBar,
    super.key,
  });

  final Widget body;
  final Widget navigationBar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          body,
          Positioned(left: 0, right: 0, bottom: 0, child: navigationBar),
        ],
      ),
    );
  }
}

class FloatingDashboardTopBar extends StatelessWidget {
  const FloatingDashboardTopBar({required this.child, super.key});

  static const double height = 108;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      key: const Key('floating-dashboard-top-bar'),
      height: height,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: ClipRect(
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (bounds) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.black, Colors.black, Colors.transparent],
                    stops: [0, 0.48, 1],
                  ).createShader(bounds),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 13, sigmaY: 13),
                    child: ColoredBox(
                      color: colors.surface.withValues(alpha: 0.9),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 10,
            left: 20,
            right: 20,
            child: SizedBox(height: 56, child: child),
          ),
        ],
      ),
    );
  }
}

class FloatingBottomBarFrame extends StatelessWidget {
  const FloatingBottomBarFrame({required this.child, super.key});

  static const double height = 96;
  static const double contentClearance = 120;

  static double bodyBottomPadding(BuildContext context) {
    return contentClearance + MediaQuery.paddingOf(context).bottom;
  }

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: SizedBox(
        key: const Key('floating-dashboard-bottom-bar'),
        height: height,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            Positioned(
              left: 20,
              right: 20,
              bottom: 20,
              height: 66,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(38),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surface.withValues(alpha: 0.56),
                      borderRadius: BorderRadius.circular(38),
                      border: Border.all(
                        color: colors.outline.withValues(alpha: 0.45),
                        width: 1.1,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
