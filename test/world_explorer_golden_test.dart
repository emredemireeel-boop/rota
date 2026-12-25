import 'check_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rota/screens/world_explorer_screen.dart';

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
  testWidgets('Dünya keşif ekranı telefon görünümünde taşmaz', (tester) async {
    await _loadFonts();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: WorldExplorerScreen(showBannerAd: false)),
    );
    await tester.pumpAndSettle();

    await checkScreen(
      tester,
      find.byType(WorldExplorerScreen),
      'world_explorer.png',
    );
  });
}
