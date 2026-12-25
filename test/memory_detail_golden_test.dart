import 'check_screen.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rota/models/travel_memory.dart';
import 'package:rota/screens/memory_detail_screen.dart';

void main() {
  testWidgets('medya detay ekranı telefon görünümünde taşmaz', (tester) async {
    final iconFont = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await iconFont.load();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final memory = TravelMemory(
      id: 'golden-memory',
      scope: MemoryScope.turkey,
      title: 'İzmir’de unutulmaz bir gün',
      note:
          'Kordon boyunca yürüdük, gün batımını izledik ve bu güzel anı rotamıza ekledik.',
      capturedAt: DateTime(2026, 8, 2),
      mediaPath: File('assets/images/rota_turkiye_card.png').absolute.path,
      mood: 'Huzurlu',
      latitude: 38.4327,
      longitude: 27.1368,
      provincePlate: 35,
      provinceName: 'İzmir',
      districtName: 'Konak',
      countryCode: 'TR',
      countryName: 'Türkiye',
    );

    await tester.pumpWidget(
      MaterialApp(home: MemoryDetailScreen(memories: [memory])),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));

    await checkScreen(
      tester,
      find.byType(MemoryDetailScreen),
      'memory_detail_top.png',
    );

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -520));
    await tester.pumpAndSettle();

    await checkScreen(
      tester,
      find.byType(MemoryDetailScreen),
      'memory_detail_details.png',
    );
  });
}
