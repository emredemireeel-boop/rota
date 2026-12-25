import 'check_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rota/screens/scratch_map_screen.dart';

void main() {
  testWidgets('Gez Kazı Türkiye haritası telefon görünümünde okunabilir', (
    tester,
  ) async {
    final iconFont = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    final outfitFont = FontLoader('Outfit')
      ..addFont(rootBundle.load('assets/fonts/Outfit-Regular.ttf'));
    final interFont = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'));
    await Future.wait([iconFont.load(), outfitFont.load(), interFont.load()]);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: ScratchMapScreen(showBannerAd: false)),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));

    await checkScreen(
      tester,
      find.byType(ScratchMapScreen),
      'scratch_map_turkey.png',
    );
  });
}
