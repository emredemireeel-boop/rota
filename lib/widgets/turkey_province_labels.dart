import 'package:flutter/material.dart';

import '../data/turkey_data.dart';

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
  // yetecek merkezler gösterilir; kazınan iller her zaman görünür kalır.
  static const Set<int> _anchorPlates = {
    1, // Adana
    6, // Ankara
    7, // Antalya
    16, // Bursa
    21, // Diyarbakır
    25, // Erzurum
    27, // Gaziantep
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
          final scale = baseScale / mapScale.clamp(1.0, 3.2).toDouble();

          final visibleProvinces = turkeyProvinces.where(
            (province) =>
                showAll ||
                highlightedPlates.contains(province.plateCode) ||
                selectedPlate == province.plateCode ||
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
              final labelWidth = (text.length > 8 ? 32.0 : 26.0) * scale;
              final labelHeight = 10.5 * scale;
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
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 1.5 * scale),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      text,
                      maxLines: 1,
                      style: TextStyle(
                        color: highlighted
                            ? Colors.white
                            : selected
                            ? const Color(0xFF5A3D08)
                            : const Color(0xFF334642),
                        fontSize: 7.1 * scale,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.18,
                        shadows: [
                          Shadow(
                            color: highlighted
                                ? Colors.black.withValues(alpha: 0.35)
                                : Colors.white.withValues(alpha: 0.95),
                            blurRadius: highlighted ? 1.8 : 2.4,
                          ),
                        ],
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
