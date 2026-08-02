import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:rota/main.dart';
import 'package:rota/models/travel_memory.dart';
import 'package:rota/screens/media_composer_screen.dart';
import 'package:rota/screens/media_map_screen.dart';
import 'package:rota/screens/memory_detail_screen.dart';
import 'package:rota/screens/scratch_map_screen.dart';
import 'package:rota/screens/world_explorer_screen.dart';

void main() {
  testWidgets('App starts', (WidgetTester tester) async {
    await tester.pumpWidget(const RotaApp());
    expect(find.text('Rota Dünya'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Yolculuğunu akıllı planla'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Yolculuğunu akıllı planla'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Rotanı nerede büyüteceksin?'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Rotanı nerede büyüteceksin?'), findsOneWidget);
    expect(find.text('Türkiye'), findsOneWidget);
    expect(find.text('Dünya'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Pasaportun Gücü'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Pasaportun Gücü'), findsOneWidget);
  });

  testWidgets('Dünya rehberi ülke araması ve kıta filtreleri sunar', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const RotaAppForTest(home: WorldExplorerScreen(showBannerAd: false)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dünyayı Keşfet'), findsOneWidget);
    expect(find.text('Ülke veya kıta ara'), findsOneWidget);
    expect(find.text('Avrupa'), findsWidgets);
    expect(find.text('Asya'), findsWidgets);

    await tester.enterText(find.byType(TextField), 'Japonya');
    await tester.pumpAndSettle();
    expect(find.text('1 ülke rehberi'), findsOneWidget);
    expect(find.text('Japonya'), findsWidgets);
  });

  testWidgets('Media composer exposes photo and video choices', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const RotaAppForTest(home: MediaComposerScreen()));

    expect(find.text('Toplu medya seç'), findsOneWidget);
    expect(
      find.text('Fotoğraf + video • Tek seferde 50 dosya'),
      findsOneWidget,
    );
    expect(find.text('Fotoğraf çek'), findsOneWidget);
    expect(find.text('Fotoğraf seç'), findsOneWidget);
    expect(find.text('Video çek'), findsOneWidget);
    expect(find.text('Video seç'), findsOneWidget);
  });

  testWidgets('Medya marker ucu her zoom seviyesinde GPS noktasında kalır', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const point = LatLng(38.4327, 27.1368);
    final memory = TravelMemory(
      id: 'marker-anchor-test',
      scope: MemoryScope.turkey,
      title: 'Konum testi',
      note: '',
      capturedAt: DateTime(2026, 8, 2),
      imageBase64:
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      mood: 'Huzurlu',
      latitude: point.latitude,
      longitude: point.longitude,
      provincePlate: 35,
      provinceName: 'İzmir',
      districtName: 'Konak',
      countryCode: 'TR',
      countryName: 'Türkiye',
    );
    final controller = MapController();
    await tester.pumpWidget(
      RotaAppForTest(
        home: MediaMapScreen(
          showBannerAd: false,
          showMapTiles: false,
          mapController: controller,
          memoriesOverride: [memory],
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    final mapFinder = find.byType(FlutterMap);
    final markerFinder = find.byKey(
      const ValueKey('media-map-marker-marker-anchor-test'),
    );

    void expectMarkerTipAtMapCenter() {
      final mapCenter = tester.getRect(mapFinder).center;
      final markerRect = tester.getRect(markerFinder);
      expect(markerRect.center.dx, closeTo(mapCenter.dx, 0.1));
      expect(markerRect.bottom, closeTo(mapCenter.dy, 0.1));
    }

    expectMarkerTipAtMapCenter();

    controller.move(point, 2.2);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expectMarkerTipAtMapCenter();

    controller.move(point, 16);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expectMarkerTipAtMapCenter();
  });

  testWidgets('Gez Kazı map switches between Turkey and world', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const RotaAppForTest(home: ScratchMapScreen()));

    expect(find.text('İl adı veya plaka ara'), findsOneWidget);
    await tester.tap(find.text('Dünya'));
    await tester.pumpAndSettle();
    expect(find.text('Ülke adı ara'), findsOneWidget);
  });

  testWidgets('Gezilmiş bir il aramadan seçilince geri alma onayı gösterilir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const RotaAppForTest(home: ScratchMapScreen()));

    await tester.tap(find.text('İl adı veya plaka ara'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Adana');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Adana'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('İl adı veya plaka ara'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Adana');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Adana'));
    await tester.pumpAndSettle();

    expect(find.text('Gez Kazı işaretini geri al'), findsOneWidget);
    expect(
      find.textContaining('Kayıtlı fotoğraf ve videolarınız silinmez'),
      findsOneWidget,
    );
  });

  testWidgets('Medya detayı bilgi, işlemler ve güvenli silme onayı gösterir', (
    WidgetTester tester,
  ) async {
    final memory = TravelMemory(
      id: 'detail-memory',
      scope: MemoryScope.turkey,
      title: 'Kordon gün batımı',
      note: 'Deniz kenarında sakin bir akşam.',
      capturedAt: DateTime(2026, 8, 2),
      imageBase64:
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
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
      RotaAppForTest(home: MemoryDetailScreen(memories: [memory])),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kordon gün batımı'), findsOneWidget);
    expect(find.text('Konak, İzmir'), findsWidgets);
    expect(find.text('Kaydet'), findsOneWidget);
    expect(find.text('Paylaş'), findsOneWidget);
    expect(find.text('Düzenle'), findsOneWidget);
    expect(find.text('Harita'), findsOneWidget);

    await tester.tap(find.byTooltip('Anı seçenekleri'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Anıyı sil'));
    await tester.pumpAndSettle();

    expect(find.text('Bu anı kalıcı olarak silinsin mi?'), findsOneWidget);
    expect(find.text('Kalıcı sil'), findsOneWidget);
  });
}

class RotaAppForTest extends StatelessWidget {
  final Widget home;

  const RotaAppForTest({super.key, required this.home});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(home: home);
  }
}
