import 'package:countries_world_map/countries_world_map.dart';
import 'package:countries_world_map/data/maps/world_map.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../data/passport_data.dart';
import '../data/turkey_data.dart';
import '../services/memory_store.dart';
import '../services/scratch_map_store.dart';
import '../widgets/rota_banner_ad.dart';
import '../theme/rota_theme.dart';
import '../widgets/turkey_province_labels.dart';

enum ScratchMapMode { turkey, world }

final Map<String, Country> _countriesByCode = {
  for (final country in passportCountries) country.code.toUpperCase(): country,
};

final Set<String> _worldCountryCodes = {
  ..._countriesByCode.keys.where(
    (code) => RegExp(r'^[A-Z]{2}$').hasMatch(code),
  ),
  'TR',
};

class ScratchMapScreen extends StatefulWidget {
  final ScratchMapMode initialMode;
  final bool showBannerAd;

  const ScratchMapScreen({
    super.key,
    this.initialMode = ScratchMapMode.turkey,
    this.showBannerAd = true,
  });

  @override
  State<ScratchMapScreen> createState() => _ScratchMapScreenState();
}

class _ScratchMapScreenState extends State<ScratchMapScreen> {
  static const _visitedColor = Color(0xFF22A06B);
  static const _selectedColor = Color(0xFFE8B85A);

  late ScratchMapMode _mode;
  late final Listenable _progressListenable;
  final ScrollController _scrollController = ScrollController();
  int? _selectedProvincePlate;
  String? _selectedCountryCode;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _progressListenable = Listenable.merge([
      ScratchMapStore.instance,
      MemoryStore.instance,
    ]);
  }

  Set<int> get _visitedProvincePlates {
    return {
      ...ScratchMapStore.instance.provincePlates,
      ...MemoryStore.instance.visitedProvincePlates,
    }..removeAll(ScratchMapStore.instance.hiddenProvincePlates);
  }

  Set<String> get _visitedCountryCodes {
    final codes = {
      ...ScratchMapStore.instance.countryCodes.map(
        (code) => code.toUpperCase(),
      ),
      ...MemoryStore.instance.visitedCountryCodes.map(
        (code) => code.toUpperCase(),
      ),
    };
    if (_visitedProvincePlates.isNotEmpty) codes.add('TR');
    codes.removeAll(
      ScratchMapStore.instance.hiddenCountryCodes.map(
        (code) => code.toUpperCase(),
      ),
    );
    return codes;
  }

  Province? _provinceForMapId(String id, String name) {
    final normalizedId = id.toUpperCase().trim();
    if (normalizedId.startsWith('TR')) {
      final digits = normalizedId.replaceAll(RegExp(r'[^0-9]'), '');
      final plate = int.tryParse(digits);
      if (plate != null) {
        final matches = turkeyProvinces.where(
          (province) => province.plateCode == plate,
        );
        if (matches.isNotEmpty) return matches.first;
      }
    }
    final normalizedName = name.toLowerCase().trim();
    final matches = turkeyProvinces.where(
      (province) => province.name.toLowerCase() == normalizedName,
    );
    return matches.isEmpty ? null : matches.first;
  }

  String _countryCodeForMapId(String id) {
    return id.trim().toUpperCase();
  }

  String _countryName(String code, String fallback) {
    if (code == 'TR') return 'Türkiye';
    return _countriesByCode[code]?.name ?? fallback;
  }

  Map<String, Color> _turkeyColors(Set<int> visited) {
    final colors = <String, Color>{};
    for (final plate in visited) {
      final code = plate.toString().padLeft(2, '0');
      colors['TR-$code'] = _visitedColor;
      colors['tr-$code'] = _visitedColor;
      colors['TR$code'] = _visitedColor;
      colors[code] = _visitedColor;
    }
    final selectedPlate = _selectedProvincePlate;
    if (selectedPlate != null && !visited.contains(selectedPlate)) {
      final code = selectedPlate.toString().padLeft(2, '0');
      colors['TR-$code'] = _selectedColor;
      colors['tr-$code'] = _selectedColor;
      colors['TR$code'] = _selectedColor;
      colors[code] = _selectedColor;
    }
    return colors;
  }

  Map<String, Color> _worldColors(Set<String> visited) {
    final colors = <String, Color>{
      for (final code in visited.where(_worldCountryCodes.contains))
        code.toLowerCase(): _visitedColor,
    };
    final selectedCode = _selectedCountryCode;
    if (selectedCode != null && !visited.contains(selectedCode)) {
      colors[selectedCode.toLowerCase()] = _selectedColor;
    }
    return colors;
  }

  Future<void> _scratchProvince(
    String id,
    String name,
    TapUpDetails details,
  ) async {
    final province = _provinceForMapId(id, name);
    if (province == null) return;
    setState(() => _selectedProvincePlate = province.plateCode);
    await _toggleProvince(province);
  }

  Future<void> _toggleProvince(Province province) async {
    if (_visitedProvincePlates.contains(province.plateCode)) {
      final confirmed = await _confirmRemove(province.name, 'il');
      if (!confirmed) return;
      await ScratchMapStore.instance.unvisitProvince(province.plateCode);
      if (!mounted) return;
      _showRemoveSuccess(
        '${province.name} geri alındı.',
        onRestore: () =>
            ScratchMapStore.instance.scratchProvince(province.plateCode),
      );
      return;
    }

    final changed = await ScratchMapStore.instance.scratchProvince(
      province.plateCode,
    );
    if (!changed || !mounted) return;
    _showScratchSuccess(
      '${province.name} kazındı!',
      onUndo: () =>
          ScratchMapStore.instance.unvisitProvince(province.plateCode),
    );
  }

  Future<void> _scratchCountry(
    String id,
    String name,
    TapUpDetails details,
  ) async {
    final code = _countryCodeForMapId(id);
    if (!_worldCountryCodes.contains(code)) return;
    final displayName = _countryName(code, name);
    setState(() => _selectedCountryCode = code);
    await _toggleCountry(code, displayName);
  }

  Future<void> _toggleCountry(String code, String displayName) async {
    if (_visitedCountryCodes.contains(code)) {
      final confirmed = await _confirmRemove(displayName, 'ülke');
      if (!confirmed) return;
      await ScratchMapStore.instance.unvisitCountry(code);
      if (!mounted) return;
      _showRemoveSuccess(
        '$displayName geri alındı.',
        onRestore: () => ScratchMapStore.instance.scratchCountry(code),
      );
      return;
    }

    final changed = await ScratchMapStore.instance.scratchCountry(code);
    if (!changed || !mounted) return;
    _showScratchSuccess(
      '$displayName kazındı!',
      onUndo: () => ScratchMapStore.instance.unvisitCountry(code),
    );
  }

  Future<bool> _confirmRemove(String name, String placeType) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(
          Icons.undo_rounded,
          color: Color(0xFFB45309),
          size: 34,
        ),
        title: const Text('Gez Kazı işaretini geri al'),
        content: Text(
          '$name için gezildi işaretini geri almak istediğinize emin misiniz? '
          'Kayıtlı fotoğraf ve videolarınız silinmez.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB45309),
            ),
            child: Text('$placeType işaretini geri al'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _openPlaceSearch() async {
    final place = await showSearch<_ScratchPlace?>(
      context: context,
      delegate: _ScratchPlaceSearchDelegate(
        mode: _mode,
        visitedProvincePlates: _visitedProvincePlates,
        visitedCountryCodes: _visitedCountryCodes,
      ),
    );
    if (place == null || !mounted) return;
    if (place.mode == ScratchMapMode.turkey) {
      final matches = turkeyProvinces.where(
        (province) => province.plateCode == place.provincePlate,
      );
      if (matches.isNotEmpty) await _toggleProvince(matches.first);
    } else {
      await _toggleCountry(place.countryCode!, place.name);
    }
  }

  void _showScratchSuccess(String message, {required VoidCallback onUndo}) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF153F35),
          content: Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: Color(0xFFFFD166)),
              const SizedBox(width: 10),
              Expanded(child: Text(message)),
            ],
          ),
          action: SnackBarAction(
            label: 'Geri al',
            textColor: const Color(0xFFFFD166),
            onPressed: onUndo,
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _showRemoveSuccess(String message, {required VoidCallback onRestore}) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text('$message Fotoğraf ve videoların korundu.'),
          action: SnackBarAction(label: 'Yeniden ekle', onPressed: onRestore),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RotaColors.cream,
      bottomNavigationBar: widget.showBannerAd ? const RotaBannerAd() : null,
      body: SafeArea(
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _JourneyScreenPainter()),
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: AnimatedBuilder(
                  animation: _progressListenable,
                  builder: (context, _) {
                    final provinces = _visitedProvincePlates;
                    final countries = _visitedCountryCodes
                        .where(_worldCountryCodes.contains)
                        .toSet();
                    final currentCount = _mode == ScratchMapMode.turkey
                        ? provinces.length
                        : countries.length;

                    return ListView(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 36),
                      children: [
                        _JourneyHeader(onBack: () => Navigator.pop(context)),
                        const SizedBox(height: 14),
                        _ModeSelector(
                          mode: _mode,
                          onChanged: (mode) => setState(() {
                            _mode = mode;
                            _selectedProvincePlate = null;
                            _selectedCountryCode = null;
                          }),
                        ),
                        const SizedBox(height: 15),
                        _PlaceSearchButton(
                          mode: _mode,
                          onTap: _openPlaceSearch,
                        ),
                        const SizedBox(height: 18),
                        _ScratchMapCard(
                          mode: _mode,
                          turkeyColors: _turkeyColors(provinces),
                          worldColors: _worldColors(countries),
                          visitedProvincePlates: provinces,
                          visitedCountryCodes: countries,
                          selectedProvincePlate: _selectedProvincePlate,
                          selectedCountryCode: _selectedCountryCode,
                          visitedCount: currentCount,
                          onProvinceTap: _scratchProvince,
                          onCountryTap: _scratchCountry,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JourneyHeader extends StatelessWidget {
  final VoidCallback onBack;

  const _JourneyHeader({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth > 600;
        return SizedBox(
          height: wide ? 134 : 116,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                left: wide ? 92 : 48,
                top: 5,
                child: Icon(
                  Icons.air_rounded,
                  size: wide ? 45 : 32,
                  color: const Color(0xFFCAA66A).withValues(alpha: 0.42),
                ),
              ),
              Positioned(
                right: wide ? 84 : 42,
                bottom: 5,
                child: Icon(
                  Icons.account_balance_rounded,
                  size: wide ? 66 : 48,
                  color: RotaColors.sage.withValues(alpha: 0.24),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: _HeaderActionButton(
                  tooltip: 'Geri',
                  icon: Icons.arrow_back_rounded,
                  onTap: onBack,
                ),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Gez Kazı',
                    style: GoogleFonts.outfit(
                      fontSize: wide ? 61 : 45,
                      height: 0.98,
                      fontWeight: FontWeight.w800,
                      color: RotaColors.ink,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    'Gezdiğin yerleri yeşile çevir',
                    style: GoogleFonts.inter(
                      fontSize: wide ? 14 : 11,
                      fontWeight: FontWeight.w700,
                      color: RotaColors.forest,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HeaderActionButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  const _HeaderActionButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: RotaColors.ink,
        elevation: 5,
        shadowColor: RotaColors.ink.withValues(alpha: 0.24),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(icon, color: Colors.white, size: 24),
          ),
        ),
      ),
    );
  }
}

class _ModeSelector extends StatelessWidget {
  final ScratchMapMode mode;
  final ValueChanged<ScratchMapMode> onChanged;

  const _ModeSelector({required this.mode, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth > 600;
        return Container(
          height: wide ? 72 : 62,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: RotaColors.paper.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: RotaColors.ink.withValues(alpha: 0.1),
                blurRadius: 22,
                offset: const Offset(0, 9),
              ),
            ],
          ),
          child: Row(
            children: [
              _ModeButton(
                label: 'Türkiye',
                icon: Icons.location_on_rounded,
                selected: mode == ScratchMapMode.turkey,
                onTap: () => onChanged(ScratchMapMode.turkey),
              ),
              _ModeButton(
                label: 'Dünya',
                icon: Icons.public_rounded,
                selected: mode == ScratchMapMode.world,
                onTap: () => onChanged(ScratchMapMode.world),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ModeButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ModeButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: selected ? RotaColors.ink : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 22,
                color: selected ? Colors.white : const Color(0xFF697A75),
              ),
              const SizedBox(width: 9),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : const Color(0xFF697A75),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaceSearchButton extends StatelessWidget {
  final ScratchMapMode mode;
  final VoidCallback onTap;

  const _PlaceSearchButton({required this.mode, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isTurkey = mode == ScratchMapMode.turkey;
    return Material(
      color: RotaColors.paper,
      elevation: 0,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFD5E0DC), width: 1.2),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: RotaColors.ink.withValues(alpha: 0.08),
                blurRadius: 22,
                offset: const Offset(0, 9),
              ),
            ],
          ),
          child: Row(
            children: [
              const Icon(
                Icons.search_rounded,
                size: 28,
                color: Color(0xFF153F35),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  isTurkey ? 'İl adı veya plaka ara' : 'Ülke adı ara',
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    color: const Color(0xFF71807C),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScratchMapCard extends StatefulWidget {
  final ScratchMapMode mode;
  final Map<String, Color> turkeyColors;
  final Map<String, Color> worldColors;
  final Set<int> visitedProvincePlates;
  final Set<String> visitedCountryCodes;
  final int? selectedProvincePlate;
  final String? selectedCountryCode;
  final int visitedCount;
  final void Function(String, String, TapUpDetails) onProvinceTap;
  final void Function(String, String, TapUpDetails) onCountryTap;

  const _ScratchMapCard({
    required this.mode,
    required this.turkeyColors,
    required this.worldColors,
    required this.visitedProvincePlates,
    required this.visitedCountryCodes,
    required this.selectedProvincePlate,
    required this.selectedCountryCode,
    required this.visitedCount,
    required this.onProvinceTap,
    required this.onCountryTap,
  });

  @override
  State<_ScratchMapCard> createState() => _ScratchMapCardState();
}

class _ScratchMapCardState extends State<_ScratchMapCard> {
  late final TransformationController _mapController;
  final GlobalKey _mapViewportKey = GlobalKey();
  double _scale = 1;

  bool get _isTurkey => widget.mode == ScratchMapMode.turkey;

  Province? get _selectedProvince {
    final plate = widget.selectedProvincePlate;
    if (plate == null) return null;
    for (final province in turkeyProvinces) {
      if (province.plateCode == plate) return province;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _mapController = TransformationController()
      ..addListener(_handleTransformationChanged);
  }

  @override
  void didUpdateWidget(covariant _ScratchMapCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode) _resetMap();
  }

  void _handleTransformationChanged() {
    final nextScale = _mapController.value.getMaxScaleOnAxis();
    if (!mounted || (nextScale - _scale).abs() < 0.035) return;
    setState(() => _scale = nextScale);
  }

  void _zoomBy(double factor) {
    final maxScale = _isTurkey ? 8.0 : 6.0;
    final target = (_scale * factor).clamp(1.0, maxScale).toDouble();
    if ((target - _scale).abs() < 0.01) return;
    final ratio = target / _scale;
    final matrix = _mapController.value.clone();
    final renderObject = _mapViewportKey.currentContext?.findRenderObject();
    if (renderObject is RenderBox) {
      final focalPoint = renderObject.size.center(Offset.zero);
      final scenePoint = _mapController.toScene(focalPoint);
      matrix
        ..translateByDouble(scenePoint.dx, scenePoint.dy, 0, 1)
        ..scaleByDouble(ratio, ratio, 1.0, 1.0)
        ..translateByDouble(-scenePoint.dx, -scenePoint.dy, 0, 1);
    } else {
      matrix.scaleByDouble(ratio, ratio, 1.0, 1.0);
    }
    _mapController.value = matrix;
  }

  void _resetMap() => _mapController.value = Matrix4.identity();

  @override
  void dispose() {
    _mapController
      ..removeListener(_handleTransformationChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final province = _selectedProvince;
    final countryCode = widget.selectedCountryCode;
    final country = countryCode == null ? null : _countriesByCode[countryCode];
    final selectedTitle = _isTurkey
        ? province?.name
        : countryCode == 'TR'
        ? 'Türkiye'
        : country?.name;
    final selectedSubtitle = _isTurkey
        ? province == null
              ? null
              : '${province.plateCode.toString().padLeft(2, '0')} plaka • ${province.region}'
        : country?.continent;
    final selectedVisited = _isTurkey
        ? province != null &&
              widget.visitedProvincePlates.contains(province.plateCode)
        : countryCode != null &&
              widget.visitedCountryCodes.contains(countryCode);

    final totalCount = _isTurkey
        ? turkeyProvinces.length
        : _worldCountryCodes.length;
    final progress = totalCount == 0 ? 0.0 : widget.visitedCount / totalCount;

    return LayoutBuilder(
      builder: (context, constraints) {
        final mapHeight = _isTurkey
            ? (constraints.maxWidth / 1.22).clamp(285.0, 580.0).toDouble()
            : (constraints.maxWidth / 1.55).clamp(260.0, 490.0).toDouble();
        return Container(
          decoration: BoxDecoration(
            color: RotaColors.paper.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: [
              BoxShadow(
                color: RotaColors.ink.withValues(alpha: 0.13),
                blurRadius: 30,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                child: SizedBox(
                  key: _mapViewportKey,
                  width: constraints.maxWidth,
                  height: mapHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const CustomPaint(painter: _MapBackdropPainter()),
                      InteractiveViewer(
                        transformationController: _mapController,
                        minScale: 1,
                        maxScale: _isTurkey ? 8 : 6,
                        boundaryMargin: const EdgeInsets.all(80),
                        child: SizedBox(
                          width: constraints.maxWidth,
                          height: mapHeight,
                          child: RepaintBoundary(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    _isTurkey ? 4 : 8,
                                    _isTurkey ? 8 : 18,
                                    _isTurkey ? 4 : 8,
                                    _isTurkey ? 8 : 18,
                                  ),
                                  child: SimpleMap(
                                    instructions: _isTurkey
                                        ? SMapTurkey.instructions
                                        : SMapWorld.instructions,
                                    fit: BoxFit.fill,
                                    defaultColor: const Color(0xFFD8DDD9),
                                    colors: _isTurkey
                                        ? widget.turkeyColors
                                        : widget.worldColors,
                                    countryBorder: CountryBorder(
                                      color: Colors.white.withValues(
                                        alpha: 0.92,
                                      ),
                                      width: _isTurkey ? 1.25 : 0.7,
                                    ),
                                    callback: _isTurkey
                                        ? widget.onProvinceTap
                                        : widget.onCountryTap,
                                  ),
                                ),
                                if (_isTurkey)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      4,
                                      8,
                                      4,
                                      8,
                                    ),
                                    child: TurkeyProvinceLabels(
                                      highlightedPlates:
                                          widget.visitedProvincePlates,
                                      selectedPlate:
                                          widget.selectedProvincePlate,
                                      mapScale: _scale,
                                      showAll: _scale >= 2.15,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 12,
                        right: 12,
                        child: Row(
                          children: [
                            _MapControlButton(
                              tooltip: 'Uzaklaştır',
                              icon: Icons.remove_rounded,
                              onTap: () => _zoomBy(1 / 1.38),
                            ),
                            const SizedBox(width: 7),
                            _MapControlButton(
                              tooltip: 'Yakınlaştır',
                              icon: Icons.add_rounded,
                              onTap: () => _zoomBy(1.38),
                            ),
                            if (_scale > 1.08) ...[
                              const SizedBox(width: 7),
                              _MapControlButton(
                                tooltip: 'Haritayı sıfırla',
                                icon: Icons.center_focus_strong_rounded,
                                onTap: _resetMap,
                                emphasized: true,
                              ),
                            ],
                          ],
                        ),
                      ),
                      Positioned(
                        left: 14,
                        right: 14,
                        bottom: 12,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: selectedTitle == null
                              ? _MapHint(
                                  key: const ValueKey('map-tap-hint'),
                                  icon: Icons.touch_app_rounded,
                                  text: _isTurkey
                                      ? 'Bir ile dokun, anında yeşile çevir'
                                      : 'Bir ülkeye dokun, anında yeşile çevir',
                                )
                              : _SelectedMapPlace(
                                  key: ValueKey(
                                    '${widget.mode.name}:$selectedTitle',
                                  ),
                                  title: selectedTitle,
                                  subtitle:
                                      selectedSubtitle ??
                                      (_isTurkey ? 'Türkiye' : 'Dünya'),
                                  visited: selectedVisited,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 17, 18, 18),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: _LegendItem(
                            color: Color(0xFF22A06B),
                            label: 'Gezildi',
                          ),
                        ),
                        const Expanded(
                          child: _LegendItem(
                            color: Color(0xFFD8DDD9),
                            label: 'Bekliyor',
                          ),
                        ),
                        _MapProgressBadge(
                          current: widget.visitedCount,
                          total: totalCount,
                          unit: _isTurkey ? 'il' : 'ülke',
                        ),
                      ],
                    ),
                    const SizedBox(height: 13),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: const Color(0xFFE7EAE7),
                        valueColor: const AlwaysStoppedAnimation(
                          Color(0xFF22A06B),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MapControlButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final bool emphasized;

  const _MapControlButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: emphasized ? RotaColors.ink : RotaColors.paper,
        elevation: 3,
        shadowColor: Colors.black26,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 37,
            height: 37,
            child: Icon(
              icon,
              size: 19,
              color: emphasized ? Colors.white : RotaColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _MapProgressBadge extends StatelessWidget {
  final int current;
  final int total;
  final String unit;

  const _MapProgressBadge({
    required this.current,
    required this.total,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F8F2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBED4C6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.map_outlined, color: RotaColors.ink, size: 20),
          const SizedBox(width: 7),
          Text(
            '$current / $total $unit',
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: RotaColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _MapHint extends StatelessWidget {
  final IconData icon;
  final String text;

  const _MapHint({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: RotaColors.paper.withValues(alpha: 0.93),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Colors.white),
        boxShadow: [
          BoxShadow(
            color: RotaColors.ink.withValues(alpha: 0.09),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: RotaColors.terracotta),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: RotaColors.inkSoft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectedMapPlace extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool visited;

  const _SelectedMapPlace({
    super.key,
    required this.title,
    required this.subtitle,
    required this.visited,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 9, 10, 9),
      decoration: BoxDecoration(
        color: visited ? const Color(0xFFEAF7F0) : const Color(0xFFFFF5D9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: visited ? const Color(0xFFC8E5D4) : const Color(0xFFF0D897),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: visited ? RotaColors.forest : RotaColors.gold,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              visited ? Icons.check_rounded : Icons.location_on_rounded,
              color: Colors.white,
              size: 21,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: RotaColors.ink,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: RotaColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: visited ? Colors.white : const Color(0xFFFFF9E9),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              visited ? 'GEZİLDİ' : 'SEÇİLDİ',
              style: GoogleFonts.inter(
                fontSize: 9,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.35,
                color: visited ? RotaColors.forest : const Color(0xFF9A6712),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapBackdropPainter extends CustomPainter {
  const _MapBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final background = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFE9F6F3), Color(0xFFD3EBEC), Color(0xFFF4EFE1)],
      ).createShader(rect);
    canvas.drawRect(rect, background);

    final wavePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.48)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (var row = 0; row < 4; row++) {
      final y = 48.0 + row * 58;
      final path = Path()..moveTo(18, y);
      for (var x = 18.0; x < size.width - 18; x += 44) {
        path.quadraticBezierTo(x + 11, y - 5, x + 22, y);
        path.quadraticBezierTo(x + 33, y + 5, x + 44, y);
      }
      canvas.drawPath(path, wavePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MapBackdropPainter oldDelegate) => false;
}

class _JourneyScreenPainter extends CustomPainter {
  const _JourneyScreenPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final background = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFFCF3), Color(0xFFF5F2E7)],
      ).createShader(rect);
    canvas.drawRect(rect, background);

    final cloudPaint = Paint()..color = Colors.white.withValues(alpha: 0.55);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.16, size.height * 0.11),
        width: size.width * 0.28,
        height: 42,
      ),
      cloudPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.82, size.height * 0.16),
        width: size.width * 0.32,
        height: 48,
      ),
      cloudPaint,
    );

    final hillPaint = Paint()..color = const Color(0xFFDCE6CE);
    final hills = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.86)
      ..quadraticBezierTo(
        size.width * 0.18,
        size.height * 0.78,
        size.width * 0.36,
        size.height * 0.88,
      )
      ..quadraticBezierTo(
        size.width * 0.58,
        size.height * 0.72,
        size.width * 0.78,
        size.height * 0.87,
      )
      ..quadraticBezierTo(
        size.width * 0.9,
        size.height * 0.78,
        size.width,
        size.height * 0.84,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(hills, hillPaint);
  }

  @override
  bool shouldRepaint(covariant _JourneyScreenPainter oldDelegate) => false;
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 13,
          height: 13,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF71807C),
            ),
          ),
        ),
      ],
    );
  }
}

class _ScratchPlace {
  final ScratchMapMode mode;
  final String name;
  final String subtitle;
  final int? provincePlate;
  final String? countryCode;

  _ScratchPlace.province(Province province)
    : mode = ScratchMapMode.turkey,
      name = province.name,
      subtitle = '${province.plateCode} plaka • ${province.region}',
      provincePlate = province.plateCode,
      countryCode = null;

  const _ScratchPlace.country({
    required this.name,
    required this.subtitle,
    required String code,
  }) : mode = ScratchMapMode.world,
       provincePlate = null,
       countryCode = code;
}

class _ScratchPlaceSearchDelegate extends SearchDelegate<_ScratchPlace?> {
  final ScratchMapMode mode;
  final Set<int> visitedProvincePlates;
  final Set<String> visitedCountryCodes;

  _ScratchPlaceSearchDelegate({
    required this.mode,
    required this.visitedProvincePlates,
    required this.visitedCountryCodes,
  }) : super(
         searchFieldLabel: mode == ScratchMapMode.turkey
             ? 'İl adı veya plaka yaz'
             : 'Ülke adı yaz',
         keyboardType: TextInputType.text,
       );

  List<_ScratchPlace> get _places {
    if (mode == ScratchMapMode.turkey) {
      final provinces = [...turkeyProvinces]
        ..sort((a, b) => a.name.compareTo(b.name));
      return provinces.map(_ScratchPlace.province).toList();
    }

    final places = <_ScratchPlace>[
      const _ScratchPlace.country(
        name: 'Türkiye',
        subtitle: 'Avrupa • Asya',
        code: 'TR',
      ),
      ..._countriesByCode.entries
          .where(
            (entry) =>
                entry.key != 'TR' && _worldCountryCodes.contains(entry.key),
          )
          .map(
            (entry) => _ScratchPlace.country(
              name: entry.value.name,
              subtitle: entry.value.continent,
              code: entry.key,
            ),
          ),
    ];
    places.sort((a, b) => a.name.compareTo(b.name));
    return places;
  }

  List<_ScratchPlace> get _filteredPlaces {
    final normalizedQuery = _normalizeSearch(query);
    if (normalizedQuery.isEmpty) return _places;
    return _places.where((place) {
      final plate = place.provincePlate?.toString() ?? '';
      return _normalizeSearch(place.name).contains(normalizedQuery) ||
          _normalizeSearch(place.subtitle).contains(normalizedQuery) ||
          plate == normalizedQuery;
    }).toList();
  }

  bool _isVisited(_ScratchPlace place) {
    if (place.mode == ScratchMapMode.turkey) {
      return visitedProvincePlates.contains(place.provincePlate);
    }
    return visitedCountryCodes.contains(place.countryCode);
  }

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      if (query.isNotEmpty)
        IconButton(
          tooltip: 'Temizle',
          onPressed: () => query = '',
          icon: const Icon(Icons.close_rounded),
        ),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(
      tooltip: 'Geri',
      onPressed: () => close(context, null),
      icon: const Icon(Icons.arrow_back_rounded),
    );
  }

  @override
  Widget buildResults(BuildContext context) => _buildPlaceList();

  @override
  Widget buildSuggestions(BuildContext context) => _buildPlaceList();

  Widget _buildPlaceList() {
    final places = _filteredPlaces;
    if (places.isEmpty) {
      return const Center(child: Text('Aradığın yer bulunamadı.'));
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: places.length,
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 68),
      itemBuilder: (context, index) {
        final place = places[index];
        final visited = _isVisited(place);
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: visited
                ? const Color(0xFFE4F6EC)
                : const Color(0xFFF0F3F2),
            child: Icon(
              visited ? Icons.check_rounded : Icons.location_on_outlined,
              color: visited
                  ? const Color(0xFF22A06B)
                  : const Color(0xFF71807C),
            ),
          ),
          title: Text(
            place.name,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            visited
                ? '${place.subtitle} • Gezildi; geri almak için seç'
                : '${place.subtitle} • Gez Kazı’ya ekle',
          ),
          onTap: () => close(context, place),
        );
      },
    );
  }
}

String _normalizeSearch(String value) {
  return value
      .trim()
      .toLowerCase()
      .replaceAll('ç', 'c')
      .replaceAll('ğ', 'g')
      .replaceAll('ı', 'i')
      .replaceAll('ö', 'o')
      .replaceAll('ş', 's')
      .replaceAll('ü', 'u');
}
