import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../data/turkey_data.dart';
import '../services/device_location_service.dart';
import '../theme/rota_theme.dart';
import '../widgets/rota_banner_ad.dart';
import 'province_detail_screen.dart';

typedef NearbyPositionProvider = Future<DevicePositionResult> Function();

class NearbyExploreScreen extends StatefulWidget {
  final NearbyPositionProvider? positionProvider;
  final bool autoLocate;
  final bool showBannerAd;

  const NearbyExploreScreen({
    super.key,
    this.positionProvider,
    this.autoLocate = true,
    this.showBannerAd = true,
  });

  @override
  State<NearbyExploreScreen> createState() => _NearbyExploreScreenState();
}

class _NearbyExploreScreenState extends State<NearbyExploreScreen> {
  bool _loading = false;
  String? _error;
  double? _latitude;
  double? _longitude;
  Province? _originProvince;
  String? _category;
  double? _radiusKm = 100;
  bool _usingGps = false;

  @override
  void initState() {
    super.initState();
    if (widget.autoLocate) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _locate());
    } else {
      final province = turkeyProvinces.firstWhere(
        (province) => province.plateCode == 34,
      );
      _originProvince = province;
      _latitude = province.lat;
      _longitude = province.lng;
    }
  }

  Future<void> _locate() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result =
          await (widget.positionProvider ?? DeviceLocationService.determine)();
      if (!mounted) return;
      final nearest = _nearestProvince(result.latitude, result.longitude);
      setState(() {
        _latitude = result.latitude;
        _longitude = result.longitude;
        _originProvince = nearest;
        _usingGps = true;
        _loading = false;
      });
    } on DeviceLocationException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = switch (error.failure) {
          DeviceLocationFailure.serviceDisabled =>
            'Konum servisi kapalı. Açabilir veya şehir seçebilirsin.',
          DeviceLocationFailure.permissionDenied =>
            'Konum izni verilmedi. İstersen şehir seçerek devam et.',
          DeviceLocationFailure.permissionDeniedForever =>
            'Konum izni ayarlardan kapalı. Şehir seçerek de keşfedebilirsin.',
          DeviceLocationFailure.unavailable =>
            'Konum şu anda alınamadı. Bir şehir seçerek devam et.',
        };
      });
    }
  }

  Province _nearestProvince(double lat, double lng) {
    return turkeyProvinces.reduce((a, b) {
      final aDistance = distanceInKm(lat, lng, a.lat, a.lng);
      final bDistance = distanceInKm(lat, lng, b.lat, b.lng);
      return aDistance <= bDistance ? a : b;
    });
  }

  void _useProvince(Province province) {
    setState(() {
      _originProvince = province;
      _latitude = province.lat;
      _longitude = province.lng;
      _usingGps = false;
      _loading = false;
      _error = null;
    });
  }

  Future<void> _selectProvince() async {
    final result = await showSearch<Province?>(
      context: context,
      delegate: _ProvinceSearchDelegate(),
    );
    if (result != null) _useProvince(result);
  }

  List<_NearbyPlace> get _results {
    final lat = _latitude;
    final lng = _longitude;
    if (lat == null || lng == null) return const [];
    final items = <_NearbyPlace>[
      for (final province in turkeyProvinces)
        for (final place in province.places)
          _NearbyPlace(
            province: province,
            place: place,
            distanceKm: distanceInKm(lat, lng, place.lat, place.lng),
          ),
    ]..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return items
        .where((item) => _category == null || item.place.category == _category)
        .where((item) => _radiusKm == null || item.distanceKm <= _radiusKm!)
        .take(40)
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final categories =
        turkeyProvinces
            .expand((province) => province.places)
            .map((place) => place.category)
            .toSet()
            .toList()
          ..sort();
    final results = _results;
    return Scaffold(
      backgroundColor: RotaColors.cream,
      appBar: AppBar(title: const Text('Yakınımda Keşfet')),
      bottomNavigationBar: widget.showBannerAd ? const RotaBannerAd() : null,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: _NearbyHero(
              loading: _loading,
              error: _error,
              province: _originProvince,
              usingGps: _usingGps,
              onLocate: _locate,
              onSelectProvince: _selectProvince,
            ),
          ),
          if (_originProvince != null) ...[
            SliverToBoxAdapter(
              child: SizedBox(
                height: 54,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 7,
                  ),
                  children: [
                    _Choice(
                      label: 'Tümü',
                      selected: _category == null,
                      onTap: () => setState(() => _category = null),
                    ),
                    ...categories.map(
                      (category) => _Choice(
                        label: category,
                        selected: _category == category,
                        onTap: () => setState(() => _category = category),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        results.isEmpty
                            ? 'Bu aralıkta sonuç yok'
                            : '${results.length} keşif noktası',
                        style: GoogleFonts.outfit(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: RotaColors.ink,
                        ),
                      ),
                    ),
                    PopupMenuButton<double?>(
                      tooltip: 'Mesafe aralığı',
                      initialValue: _radiusKm,
                      onSelected: (value) => setState(() => _radiusKm = value),
                      itemBuilder: (context) => const [
                        PopupMenuItem(value: 25, child: Text('25 km içinde')),
                        PopupMenuItem(value: 50, child: Text('50 km içinde')),
                        PopupMenuItem(value: 100, child: Text('100 km içinde')),
                        PopupMenuItem(value: 250, child: Text('250 km içinde')),
                        PopupMenuItem(
                          value: null,
                          child: Text('Mesafe sınırı yok'),
                        ),
                      ],
                      child: _RadiusButton(radiusKm: _radiusKm),
                    ),
                  ],
                ),
              ),
            ),
            if (results.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyNearby(
                  onShowAll: () => setState(() => _radiusKm = null),
                ),
              )
            else
              SliverList.separated(
                itemCount: results.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) => Padding(
                  padding: EdgeInsets.fromLTRB(
                    18,
                    0,
                    18,
                    index == results.length - 1 ? 28 : 0,
                  ),
                  child: _PlaceCard(
                    item: results[index],
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProvinceDetailScreen(
                          province: results[index].province,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ] else if (!_loading)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    'Yakındaki rotaları görmek için mevcut konumunu kullan veya bir şehir seç.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      color: RotaColors.textMuted,
                      height: 1.5,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NearbyHero extends StatelessWidget {
  final bool loading;
  final String? error;
  final Province? province;
  final bool usingGps;
  final VoidCallback onLocate;
  final VoidCallback onSelectProvince;

  const _NearbyHero({
    required this.loading,
    required this.error,
    required this.province,
    required this.usingGps,
    required this.onLocate,
    required this.onSelectProvince,
  });

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(18, 10, 18, 8),
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [RotaColors.ink, RotaColors.forest],
      ),
      borderRadius: BorderRadius.circular(28),
      boxShadow: RotaShadows.soft(),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.near_me_rounded, color: RotaColors.gold, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loading
                        ? 'Konumun bulunuyor…'
                        : province == null
                        ? 'Yakındaki güzellikleri bul'
                        : '${province!.name} çevresini keşfet',
                    style: GoogleFonts.outfit(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    error ??
                        (usingGps
                            ? 'Canlı konumuna göre en yakın rotalar sıralandı.'
                            : 'Seçtiğin şehrin merkezine göre sıralanıyor.'),
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      height: 1.35,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (loading) ...[
          const SizedBox(height: 18),
          const LinearProgressIndicator(
            minHeight: 6,
            borderRadius: BorderRadius.all(Radius.circular(8)),
            backgroundColor: Colors.white12,
            valueColor: AlwaysStoppedAnimation(RotaColors.gold),
          ),
        ] else ...[
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onLocate,
                  icon: const Icon(Icons.my_location_rounded, size: 18),
                  label: const Text('Mevcut konum'),
                  style: FilledButton.styleFrom(
                    backgroundColor: RotaColors.gold,
                    foregroundColor: RotaColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onSelectProvince,
                  icon: const Icon(Icons.location_city_rounded, size: 18),
                  label: const Text('Şehir seç'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white38),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );
}

class _Choice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: RotaColors.ink,
      backgroundColor: RotaColors.paper,
      labelStyle: TextStyle(
        color: selected ? Colors.white : RotaColors.textMuted,
        fontSize: 11,
        fontWeight: FontWeight.w800,
      ),
      side: BorderSide(color: selected ? RotaColors.ink : RotaColors.mist),
    ),
  );
}

class _RadiusButton extends StatelessWidget {
  final double? radiusKm;
  const _RadiusButton({required this.radiusKm});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: RotaColors.paper,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: RotaColors.mist),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.radar_rounded, size: 17, color: RotaColors.forest),
        const SizedBox(width: 6),
        Text(
          radiusKm == null ? 'Tümü' : '${radiusKm!.round()} km',
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}

class _PlaceCard extends StatelessWidget {
  final _NearbyPlace item;
  final VoidCallback onTap;
  const _PlaceCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Ink(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: RotaColors.paper,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: RotaColors.mist),
        ),
        child: Row(
          children: [
            Container(
              width: 53,
              height: 53,
              decoration: BoxDecoration(
                color: _categoryColor(
                  item.place.category,
                ).withValues(alpha: .14),
                borderRadius: BorderRadius.circular(17),
              ),
              child: Icon(
                _categoryIcon(item.place.category),
                color: _categoryColor(item.place.category),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.place.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: RotaColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${item.province.name} • ${item.place.category}',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: RotaColors.forest,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.place.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      color: RotaColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 9),
            Column(
              children: [
                Text(
                  _distanceLabel(item.distanceKm),
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: RotaColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      color: RotaColors.gold,
                      size: 14,
                    ),
                    Text(
                      '${item.place.rating}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _EmptyNearby extends StatelessWidget {
  final VoidCallback onShowAll;
  const _EmptyNearby({required this.onShowAll});
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.travel_explore_rounded,
            size: 45,
            color: RotaColors.sage,
          ),
          const SizedBox(height: 10),
          const Text('Bu mesafede kayıtlı keşif noktası yok.'),
          TextButton(
            onPressed: onShowAll,
            child: const Text('Tüm rotaları göster'),
          ),
        ],
      ),
    ),
  );
}

class _NearbyPlace {
  final Province province;
  final Place place;
  final double distanceKm;
  const _NearbyPlace({
    required this.province,
    required this.place,
    required this.distanceKm,
  });
}

class _ProvinceSearchDelegate extends SearchDelegate<Province?> {
  @override
  String get searchFieldLabel => 'Şehir ara';

  @override
  List<Widget> buildActions(BuildContext context) => [
    if (query.isNotEmpty)
      IconButton(
        onPressed: () => query = '',
        icon: const Icon(Icons.clear_rounded),
      ),
  ];

  @override
  Widget buildLeading(BuildContext context) => IconButton(
    onPressed: () => close(context, null),
    icon: const Icon(Icons.arrow_back_rounded),
  );

  @override
  Widget buildResults(BuildContext context) => _results();

  @override
  Widget buildSuggestions(BuildContext context) => _results();

  Widget _results() {
    final normalized = query.toLowerCase();
    final items = turkeyProvinces
        .where((province) => province.name.toLowerCase().contains(normalized))
        .toList();
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: items.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) => ListTile(
        leading: CircleAvatar(
          backgroundColor: RotaColors.mist,
          foregroundColor: RotaColors.forest,
          child: Text('${items[index].plateCode}'),
        ),
        title: Text(
          items[index].name,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(items[index].region),
        onTap: () => close(context, items[index]),
      ),
    );
  }
}

double distanceInKm(double lat1, double lon1, double lat2, double lon2) {
  const earthRadiusKm = 6371.0;
  final dLat = _toRadians(lat2 - lat1);
  final dLon = _toRadians(lon2 - lon1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_toRadians(lat1)) *
          math.cos(_toRadians(lat2)) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  return earthRadiusKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

double _toRadians(double degrees) => degrees * math.pi / 180;

String _distanceLabel(double distance) =>
    distance < 1 ? '${(distance * 1000).round()} m' : '${distance.round()} km';

IconData _categoryIcon(String category) {
  final value = category.toLowerCase();
  if (value.contains('doğa')) return Icons.forest_rounded;
  if (value.contains('tarih')) return Icons.account_balance_rounded;
  if (value.contains('plaj')) return Icons.beach_access_rounded;
  if (value.contains('müze')) return Icons.museum_rounded;
  return Icons.place_rounded;
}

Color _categoryColor(String category) {
  final value = category.toLowerCase();
  if (value.contains('doğa')) return RotaColors.forest;
  if (value.contains('tarih')) return RotaColors.terracotta;
  if (value.contains('plaj')) return const Color(0xFF2E8A9E);
  return RotaColors.inkSoft;
}
