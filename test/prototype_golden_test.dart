import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarcare/main.dart';

void main() {
  final goldenKey = GlobalKey();

  setUpAll(() async {
    final fontLoader = FontLoader('Roboto')
      ..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Roboto-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
    final iconLoader = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('assets/fonts/MaterialIcons-Regular.otf'));
    await Future.wait([fontLoader.load(), iconLoader.load()]);
  });

  Future<void> pumpPrototype(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      RepaintBoundary(key: goldenKey, child: const TarCareApp()),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('renders presentation prototype screens', (tester) async {
    await pumpPrototype(tester);
    await expectLater(
      find.byKey(goldenKey),
      matchesGoldenFile('goldens/home.png'),
    );

    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byKey(goldenKey),
      matchesGoldenFile('goldens/create.png'),
    );

    await tester.tap(find.text('Track'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byKey(goldenKey),
      matchesGoldenFile('goldens/timeline.png'),
    );

    await tester.tap(find.text('Admin'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byKey(goldenKey),
      matchesGoldenFile('goldens/admin.png'),
    );
  });
}
