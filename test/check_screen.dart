import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

// The reference PNGs use the Windows rasterizer. Keep exact comparisons
// there and capture the Mac renders for review alongside the signed archive.
Future<void> checkScreen(
  WidgetTester tester,
  Finder screen,
  String name,
) async {
  expect(screen, findsOneWidget);
  expect(tester.takeException(), isNull);
  expect(
    tester.getSize(screen),
    tester.view.physicalSize / tester.view.devicePixelRatio,
  );
  if (Platform.isMacOS && const bool.fromEnvironment('CAPTURE_MAC_GOLDENS')) {
    await tester.runAsync(() async {
      final image = await captureImage(tester.element(screen));
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();

      final file = File('build/mac-goldens/$name');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
    });
    return;
  }
  await expectLater(screen, matchesGoldenFile('goldens/$name'));
}
