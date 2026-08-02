import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rota/models/travel_achievement.dart';
import 'package:rota/models/travel_memory.dart';
import 'package:rota/screens/achievements_screen.dart';
import 'package:rota/screens/nearby_explore_screen.dart';
import 'package:rota/screens/passport_visa_assistant_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('rozet kataloğu tam 100 benzersiz ve çalışan başarı içerir', () {
    expect(AchievementCatalog.all, hasLength(100));
    expect(
      AchievementCatalog.all.map((achievement) => achievement.id).toSet(),
      hasLength(100),
    );

    final stats = TravelStats.fromTravelData(
      memories: [
        TravelMemory(
          id: 'first-memory',
          scope: MemoryScope.turkey,
          title: 'İlk rota',
          note: '',
          capturedAt: DateTime(2026, 8, 2),
          mood: 'Mutlu',
          latitude: 38.42,
          longitude: 27.14,
          provincePlate: 35,
          provinceName: 'İzmir',
          districtName: 'Konak',
        ),
      ],
      provincePlates: {35},
      countryCodes: {'TR'},
    );

    expect(AchievementCatalog.all.first.isUnlocked(stats), isTrue);
    expect(
      AchievementCatalog.all
          .firstWhere((achievement) => achievement.id == 'geotag_1')
          .isUnlocked(stats),
      isTrue,
    );
  });

  test(
    'yakınlık hesabı aynı noktada sıfır ve şehirler arasında tutarlıdır',
    () {
      expect(distanceInKm(38.42, 27.14, 38.42, 27.14), closeTo(0, .001));
      expect(
        distanceInKm(38.42, 27.14, 41.01, 28.98),
        inInclusiveRange(320, 350),
      );
    },
  );

  testWidgets('Yakınımda Keşfet GPS ve manuel şehir seçenekleri sunar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: NearbyExploreScreen(autoLocate: false, showBannerAd: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Yakınımda Keşfet'), findsOneWidget);
    expect(find.text('Mevcut konum'), findsOneWidget);
    expect(find.text('Şehir seç'), findsOneWidget);
    expect(find.textContaining('İstanbul çevresini keşfet'), findsOneWidget);
    expect(find.textContaining('keşif noktası'), findsOneWidget);
  });

  testWidgets('Vize asistanı ülke seçip kişisel kontrol listesi açar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: PassportVisaAssistantScreen(showBannerAd: false)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pasaport ve Vize Asistanı'), findsOneWidget);
    expect(find.text('Nereye gidiyorsun? Ülke ara'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Azerbaycan');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Azerbaycan').last);
    await tester.pumpAndSettle();

    expect(find.text('Hazırlık listem'), findsOneWidget);
    expect(find.text('Yeni tip kimlik kartı'), findsOneWidget);
    expect(find.text('Ülke rehberini aç'), findsOneWidget);
  });

  testWidgets('100 rozet ekranı ilerleme özeti ve filtreleri gösterir', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: AchievementsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Rota Rozetleri'), findsOneWidget);
    expect(find.textContaining('/ 100 rozet'), findsOneWidget);
    expect(find.text('Türkiye'), findsOneWidget);
    expect(find.text('Dünya'), findsOneWidget);
    expect(find.text('Medya'), findsOneWidget);
  });
}
