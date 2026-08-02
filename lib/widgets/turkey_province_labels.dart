import 'package:flutter/material.dart';
import 'package:countries_world_map/countries_world_map.dart';
import 'package:google_fonts/google_fonts.dart';

import '../data/turkey_data.dart';

/// Paket içindeki Türkiye SVG'sinin özgün 792.5976 × 334.55841 görünüm alanı.
/// Harita bu oran dışında çizilirse iller dikey veya yatay olarak esner.
const double turkeyPoliticalMapAspectRatio = 792.5976 / 334.55841;

/// İl şekilleri ile etiketleri aynı doğal oranlı koordinat düzleminde tutar.
class TurkeyPoliticalMapCanvas extends StatelessWidget {
  final Map<String, Color> colors;
  final void Function(String, String, TapUpDetails) onProvinceTap;
  final Set<int> highlightedPlates;
  final int? selectedPlate;
  final double mapScale;
  final bool showAllLabels;
  final Key? shapesKey;
  final Key? labelsKey;

  const TurkeyPoliticalMapCanvas({
    super.key,
    required this.colors,
    required this.onProvinceTap,
    this.highlightedPlates = const {},
    this.selectedPlate,
    this.mapScale = 1,
    this.showAllLabels = false,
    this.shapesKey,
    this.labelsKey,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: turkeyPoliticalMapAspectRatio,
      child: Stack(
        fit: StackFit.expand,
        children: [
          SimpleMap(
            key: shapesKey,
            instructions: SMapTurkey.instructions,
            fit: BoxFit.contain,
            defaultColor: const Color(0xFFD8DDD9),
            colors: colors,
            countryBorder: CountryBorder(
              color: Colors.white.withValues(alpha: 0.96),
              width: 1.25,
            ),
            callback: onProvinceTap,
          ),
          TurkeyProvinceLabels(
            key: labelsKey,
            highlightedPlates: highlightedPlates,
            selectedPlate: selectedPlate,
            mapScale: mapScale,
            showAll: showAllLabels,
          ),
        ],
      ),
    );
  }
}

/// Türkiye SVG haritasının üstüne, haritayla birlikte yakınlaşıp uzaklaşan
/// il adlarını yerleştirir.
class TurkeyProvinceLabels extends StatelessWidget {
  final Set<int> highlightedPlates;
  final bool showAll;
  final int? selectedPlate;
  final double mapScale;

  const TurkeyProvinceLabels({
    super.key,
    this.highlightedPlates = const {},
    this.showAll = true,
    this.selectedPlate,
    this.mapScale = 1,
  });

  static const _minLongitude = 25.55;
  static const _maxLongitude = 44.85;
  static const _minLatitude = 35.75;
  static const _maxLatitude = 42.15;

  // Uzun adları okunamayacak kadar küçültmek yerine harita diline uygun,
  // yaygın ve anlaşılır kısa biçimler kullanılır.
  static const Map<int, String> _shortNames = {
    3: 'Afyon',
    46: 'K.Maraş',
    63: 'Ş.Urfa',
  };

  // Telefon ekranında 81 etiketi aynı anda gösterilirse özellikle Marmara ve
  // İç Anadolu'da kaçınılmaz olarak üst üste gelir. İlk görünümde yön bulmaya
  // yetecek merkezler gösterilir, diğer adlar yakınlaştırıldıkça açılır.
  static const Set<int> _anchorPlates = {
    1, // Adana
    6, // Ankara
    7, // Antalya
    16, // Bursa
    21, // Diyarbakır
    25, // Erzurum
    34, // İstanbul
    35, // İzmir
    38, // Kayseri
    42, // Konya
    55, // Samsun
    61, // Trabzon
    65, // Van
  };

  // Şehir merkezleri ile il geometrilerinin görsel merkezi her zaman aynı
  // değildir. Özellikle sıkışık bölgelerde birkaç piksellik düzeltme, etiketin
  // komşu ilin üstüne kaymasını önler.
  static const Map<int, Offset> _positionTweaks = {
    14: Offset(1, -2), // Bolu
    34: Offset(-2, -1), // İstanbul
    41: Offset(2, 1), // Kocaeli
    54: Offset(3, -1), // Sakarya
    69: Offset(0, -2), // Bayburt
    72: Offset(2, 1), // Batman
    77: Offset(1, 3), // Yalova
    79: Offset(-2, 3), // Kilis
    80: Offset(2, 1), // Osmaniye
    81: Offset(2, -2), // Düzce
  };

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final mapWidth = constraints.maxWidth;
          final mapHeight = constraints.maxHeight;
          final baseScale = (mapWidth / 390).clamp(0.78, 1.65).toDouble();
          // Etiketler haritayla birlikte konum değiştirir ancak ekranda gereksiz
          // büyümez. Böylece yakınlaştırıldığında iller birbirinden uzaklaşırken
          // adlar aynı okunabilir boyutta kalır.
          final scale = baseScale / mapScale.clamp(1.0, 8.0).toDouble();
          final showHighlightedLabels = mapScale >= 1.65;

          final visibleProvinces = turkeyProvinces.where(
            (province) =>
                showAll ||
                selectedPlate == province.plateCode ||
                (showHighlightedLabels &&
                    highlightedPlates.contains(province.plateCode)) ||
                _anchorPlates.contains(province.plateCode),
          );

          return Stack(
            clipBehavior: Clip.hardEdge,
            children: visibleProvinces.map((province) {
              final rawX =
                  (province.lng - _minLongitude) /
                  (_maxLongitude - _minLongitude);
              final rawY =
                  (_maxLatitude - province.lat) / (_maxLatitude - _minLatitude);
              final highlighted = highlightedPlates.contains(
                province.plateCode,
              );
              final selected = selectedPlate == province.plateCode;
              final text = _shortNames[province.plateCode] ?? province.name;
              final labelWidth =
                  (text.length * 5.4 + 9).clamp(29.0, 62.0).toDouble() * scale;
              final labelHeight = 14 * scale;
              final tweak = _positionTweaks[province.plateCode] ?? Offset.zero;

              // Kenardaki illerin etiketlerini haritanın dışına taşırmamak için
              // koordinatlara küçük ve dengeli bir güvenli alan uygulanır.
              final x = 0.025 + rawX.clamp(0.0, 1.0).toDouble() * 0.95;
              final y = 0.045 + rawY.clamp(0.0, 1.0).toDouble() * 0.91;
              final left = (x * mapWidth - labelWidth / 2 + tweak.dx * scale)
                  .clamp(0.0, mapWidth - labelWidth)
                  .toDouble();
              final top = (y * mapHeight - labelHeight / 2 + tweak.dy * scale)
                  .clamp(0.0, mapHeight - labelHeight)
                  .toDouble();

              return Positioned(
                key: ValueKey('province-label-${province.plateCode}'),
                left: left,
                top: top,
                width: labelWidth,
                height: labelHeight,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFFF7D98A).withValues(alpha: 0.94)
                        : highlighted
                        ? const Color(0xFF287B56).withValues(alpha: 0.92)
                        : Colors.white.withValues(alpha: showAll ? 0.76 : 0.9),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected
                          ? const Color(0xFFB97A19)
                          : highlighted
                          ? const Color(0xFF1F6847)
                          : const Color(0xFFB9CBC5).withValues(alpha: 0.72),
                      width: 0.55 * scale,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF173D36).withValues(alpha: 0.1),
                        blurRadius: 2.4 * scale,
                        offset: Offset(0, 0.8 * scale),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 2.5 * scale),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        text,
                        maxLines: 1,
                        style: GoogleFonts.inter(
                          color: highlighted
                              ? Colors.white
                              : selected
                              ? const Color(0xFF563A09)
                              : const Color(0xFF203E39),
                          fontSize: 8.7 * scale,
                          height: 1,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.12,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}
