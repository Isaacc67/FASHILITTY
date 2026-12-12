import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarcare/screens/profile_photo_crop_screen.dart';

void main() {
  testWidgets('dragging changes the square avatar export', (tester) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const colors = [Colors.red, Colors.green, Colors.blue];
    for (var i = 0; i < colors.length; i++) {
      canvas.drawRect(
        Rect.fromLTWH(i * 100.0, 0, 100, 100),
        Paint()..color = colors[i],
      );
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(300, 100);
    picture.dispose();
    addTearDown(image.dispose);

    Uint8List? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await Navigator.of(context).push<Uint8List>(
                MaterialPageRoute(
                  builder: (_) => ProfilePhotoCropScreen(image: image),
                ),
              );
            },
            child: const Text('Open crop'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open crop'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(result, isNull);

    await tester.tap(find.text('Open crop'));
    await tester.pumpAndSettle();
    final viewport = find.byType(InteractiveViewer);
    await tester.dragFrom(
      tester.getCenter(viewport) - const Offset(110, 0),
      const Offset(320, 0),
    );
    await tester.pumpAndSettle();

    await tester.runAsync(() => tester.tap(find.text('Use photo')));
    for (var attempt = 0; result == null && attempt < 20; attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(result, isNotNull);
    final pixel = await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(result!);
      final cropped = (await codec.getNextFrame()).image;
      try {
        expect(cropped.width, 512);
        expect(cropped.height, 512);
        final data = (await cropped.toByteData())!;
        return data.getUint32((256 * cropped.width + 256) * 4);
      } finally {
        cropped.dispose();
        codec.dispose();
      }
    });
    await tester.pumpAndSettle();
    expect(pixel, 0xf44336ff);
  });
}
