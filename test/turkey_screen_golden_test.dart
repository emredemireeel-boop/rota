import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rota/screens/turkey_screen.dart';
import 'package:rota/widgets/turkey_map_widget.dart';
import 'package:rota/widgets/turkey_province_labels.dart';

Future<void> _loadFonts() async {
  final iconFont = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  final outfitFont = FontLoader('Outfit')
    ..addFont(rootBundle.load('assets/fonts/Outfit-Regular.ttf'));
  final interFont = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'));
  await Future.wait([iconFont.load(), outfitFont.load(), interFont.load()]);
}

void main() {
  testWidgets('Türkiye keşif ekranı telefon görünümünde taşmaz', (
    tester,
  ) async {
    await _loadFonts();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: TurkeyScreen(showBannerAd: false)),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(TurkeyScreen),
      matchesGoldenFile('goldens/turkey_explorer.png'),
    );
  });

  testWidgets('siyasi harita ve şehir etiketleri aynı koordinat kutusundadır', (
    tester,
  ) async {
    await _loadFonts();
    tester.view.physicalSize = const Size(900, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: InteractiveTurkeyMap(onProvinceSelected: (_) {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final shapes = tester.getRect(
      find.byKey(const ValueKey('turkey-political-map-shapes')),
    );
    final labels = tester.getRect(
      find.byKey(const ValueKey('turkey-political-map-labels')),
    );

    expect(labels.left, closeTo(shapes.left, 0.1));
    expect(labels.top, closeTo(shapes.top, 0.1));
    expect(labels.width, closeTo(shapes.width, 0.1));
    expect(labels.height, closeTo(shapes.height, 0.1));
    expect(
      shapes.width / shapes.height,
      closeTo(turkeyPoliticalMapAspectRatio, 0.01),
    );
  });
}
