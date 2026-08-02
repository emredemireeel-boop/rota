import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rota/widgets/turkey_province_labels.dart';

void main() {
  testWidgets('il etiketleri küçük haritada sınırların içinde kalır', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 320,
              height: 180,
              child: TurkeyProvinceLabels(),
            ),
          ),
        ),
      ),
    );

    final mapRect = tester.getRect(find.byType(TurkeyProvinceLabels));
    for (var plate = 1; plate <= 81; plate++) {
      final label = find.byKey(ValueKey('province-label-$plate'));
      expect(label, findsOneWidget);
      final rect = tester.getRect(label);
      expect(rect.left, greaterThanOrEqualTo(mapRect.left));
      expect(rect.top, greaterThanOrEqualTo(mapRect.top));
      expect(rect.right, lessThanOrEqualTo(mapRect.right));
      expect(rect.bottom, lessThanOrEqualTo(mapRect.bottom));
    }
  });

  testWidgets('uzun il adları okunabilir kısa biçimde gösterilir', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          width: 360,
          height: 220,
          child: TurkeyProvinceLabels(highlightedPlates: {46, 63}),
        ),
      ),
    );

    expect(find.text('Afyon'), findsOneWidget);
    expect(find.text('K.Maraş'), findsOneWidget);
    expect(find.text('Ş.Urfa'), findsOneWidget);
  });

  testWidgets('telefon görünümünde yalnızca yön bulma etiketleri gösterilir', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          width: 360,
          height: 190,
          child: TurkeyProvinceLabels(showAll: false),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('province-label-34')), findsOneWidget);
    expect(find.byKey(const ValueKey('province-label-6')), findsOneWidget);
    expect(find.byKey(const ValueKey('province-label-58')), findsNothing);
  });

  testWidgets('seçilen il kompakt görünümde de okunabilir kalır', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          width: 360,
          height: 190,
          child: TurkeyProvinceLabels(
            showAll: false,
            selectedPlate: 58,
            mapScale: 1.6,
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('province-label-58')), findsOneWidget);
    expect(find.text('Sivas'), findsOneWidget);
  });

  testWidgets('gezilen il adları yalnızca yeterince yakınlaşınca açılır', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          width: 390,
          height: 310,
          child: TurkeyProvinceLabels(showAll: false, highlightedPlates: {58}),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('province-label-58')), findsNothing);

    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          width: 390,
          height: 310,
          child: TurkeyProvinceLabels(
            showAll: false,
            highlightedPlates: {58},
            mapScale: 1.7,
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('province-label-58')), findsOneWidget);
  });

  testWidgets('uzak görünümde ana şehir etiketleri çakışmaz', (tester) async {
    const anchorPlates = <int>[
      1,
      6,
      7,
      16,
      21,
      25,
      34,
      35,
      38,
      42,
      55,
      61,
      65,
    ];
    await tester.pumpWidget(
      const MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 390,
            height: 310,
            child: TurkeyProvinceLabels(showAll: false),
          ),
        ),
      ),
    );

    final rects = <int, Rect>{
      for (final plate in anchorPlates)
        plate: tester.getRect(find.byKey(ValueKey('province-label-$plate'))),
    };
    for (var i = 0; i < anchorPlates.length; i++) {
      for (var j = i + 1; j < anchorPlates.length; j++) {
        final first = anchorPlates[i];
        final second = anchorPlates[j];
        expect(
          rects[first]!.overlaps(rects[second]!),
          isFalse,
          reason: '$first ve $second plaka etiketleri üst üste biniyor.',
        );
      }
    }
  });
}
