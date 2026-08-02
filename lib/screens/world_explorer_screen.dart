import 'package:countries_world_map/countries_world_map.dart';
import 'package:countries_world_map/data/maps/world_map.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../data/country_social_data.dart';
import '../data/passport_data.dart';
import '../services/memory_store.dart';
import '../theme/rota_theme.dart';
import '../widgets/rota_banner_ad.dart';
import 'country_detail_screen.dart';

/// Ülkeleri kültür, coğrafya ve seyahat bilgileriyle keşfetme ekranı.
/// Pasaport/vize panelinden özellikle ayrı tutulur.
class WorldExplorerScreen extends StatefulWidget {
  final bool showBannerAd;

  const WorldExplorerScreen({super.key, this.showBannerAd = true});

  @override
  State<WorldExplorerScreen> createState() => _WorldExplorerScreenState();
}

class _WorldExplorerScreenState extends State<WorldExplorerScreen> {
  static const _continents = <String>[
    'Tümü',
    'Avrupa',
    'Asya',
    'Afrika',
    'Amerika',
    'Okyanusya',
  ];

  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String _selectedContinent = 'Tümü';

  List<Country> get _filteredCountries {
    final normalizedQuery = _normalize(_query);
    final result = passportCountries.where((country) {
      final continentMatches =
          _selectedContinent == 'Tümü' ||
          country.continent == _selectedContinent;
      final queryMatches =
          normalizedQuery.isEmpty ||
          _normalize(country.name).contains(normalizedQuery) ||
          _normalize(country.continent).contains(normalizedQuery);
      return continentMatches && queryMatches;
    }).toList()..sort((a, b) => a.name.compareTo(b.name));
    return result;
  }

  static String _normalize(String value) => value
      .toLowerCase()
      .replaceAll('ı', 'i')
      .replaceAll('ğ', 'g')
      .replaceAll('ü', 'u')
      .replaceAll('ş', 's')
      .replaceAll('ö', 'o')
      .replaceAll('ç', 'c');

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openCountry(Country country) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CountryDetailScreen(country: country)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredCountries;
    return Scaffold(
      backgroundColor: RotaColors.cream,
      bottomNavigationBar: widget.showBannerAd ? const RotaBannerAd() : null,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: _WorldExplorerHeader(
              countryCount: passportCountries.length,
              onBack: () => Navigator.pop(context),
            ),
          ),
          SliverToBoxAdapter(child: _buildSearchBar()),
          SliverToBoxAdapter(child: _buildContinentFilters()),
          SliverToBoxAdapter(
            child: _WorldExplorerMap(onCountryTap: _openCountry),
          ),
          SliverToBoxAdapter(
            child: _WorldSummary(
              countryCount: passportCountries.length,
              continentCount: passportCountries
                  .map((country) => country.continent)
                  .toSet()
                  .length,
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 7),
              child: Row(
                children: [
                  const Icon(
                    Icons.travel_explore_rounded,
                    size: 19,
                    color: RotaColors.forest,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      '${filtered.length} ülke rehberi',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: RotaColors.inkSoft,
                      ),
                    ),
                  ),
                  Text(
                    _selectedContinent,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: RotaColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (filtered.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: _EmptyCountrySearch(),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 5, 16, 110),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final country = filtered[index];
                  return _CountryExplorerCard(
                    country: country,
                    onTap: () => _openCountry(country),
                  );
                }, childCount: filtered.length),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.97),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFD7E2DD)),
          boxShadow: [
            BoxShadow(
              color: RotaColors.ink.withValues(alpha: 0.08),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          onChanged: (value) => setState(() => _query = value),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Ülke veya kıta ara',
            hintStyle: GoogleFonts.inter(
              color: const Color(0xFF71807C),
              fontWeight: FontWeight.w600,
            ),
            prefixIcon: const Icon(
              Icons.search_rounded,
              size: 27,
              color: RotaColors.ink,
            ),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Aramayı temizle',
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _query = '');
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 18),
          ),
        ),
      ),
    );
  }

  Widget _buildContinentFilters() {
    return SizedBox(
      height: 52,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: _continents.length,
        itemBuilder: (context, index) {
          final continent = _continents[index];
          final selected = continent == _selectedContinent;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FilterChip(
              label: Text(continent),
              selected: selected,
              onSelected: (_) => setState(() => _selectedContinent = continent),
              selectedColor: RotaColors.ink,
              backgroundColor: Colors.white.withValues(alpha: 0.92),
              side: BorderSide(
                color: selected ? RotaColors.ink : const Color(0xFFDCE4E0),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
              showCheckmark: false,
              labelStyle: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : RotaColors.inkSoft,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            ),
          );
        },
      ),
    );
  }
}

class _WorldExplorerHeader extends StatelessWidget {
  final int countryCount;
  final VoidCallback onBack;

  const _WorldExplorerHeader({
    required this.countryCount,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(18, 8, 18, 12),
        height: 225,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          image: const DecorationImage(
            image: AssetImage('assets/images/rota_dunya_card.png'),
            fit: BoxFit.cover,
          ),
          border: Border.all(color: Colors.white, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: RotaColors.ink.withValues(alpha: 0.16),
              blurRadius: 30,
              offset: const Offset(0, 13),
            ),
          ],
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x2B001C1D), Color(0xEF062E30)],
              stops: [0.18, 1],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Material(
                      color: Colors.white.withValues(alpha: 0.94),
                      shape: const CircleBorder(),
                      child: InkWell(
                        onTap: onBack,
                        customBorder: const CircleBorder(),
                        child: const SizedBox(
                          width: 45,
                          height: 45,
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: RotaColors.ink,
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '🌍  $countryCount ülke',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: RotaColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  'Dünyayı Keşfet',
                  style: GoogleFonts.outfit(
                    fontSize: 32,
                    height: 1,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    shadows: const [
                      Shadow(color: Colors.black38, blurRadius: 12),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Ülkeler, kültürler, lezzetler ve görülmesi gereken yerler',
                  maxLines: 2,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.88),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WorldExplorerMap extends StatefulWidget {
  final ValueChanged<Country> onCountryTap;

  const _WorldExplorerMap({required this.onCountryTap});

  @override
  State<_WorldExplorerMap> createState() => _WorldExplorerMapState();
}

class _WorldExplorerMapState extends State<_WorldExplorerMap> {
  String? _selectedCode;

  static Color _continentColor(String continent) {
    switch (continent) {
      case 'Avrupa':
        return const Color(0xFF3F7D78);
      case 'Asya':
        return const Color(0xFFD29B55);
      case 'Afrika':
        return const Color(0xFFB96E4A);
      case 'Amerika':
        return const Color(0xFF5C88B7);
      case 'Okyanusya':
        return const Color(0xFF9274B4);
      default:
        return const Color(0xFF9AAEAA);
    }
  }

  Map<String, Color> _mapColors() {
    final colors = <String, Color>{};
    for (final country in passportCountries) {
      colors[country.code.toLowerCase()] = _continentColor(
        country.continent,
      ).withValues(alpha: 0.86);
    }
    colors['tr'] = RotaColors.forest;
    if (_selectedCode case final code?) {
      colors[code] = RotaColors.gold;
    }
    return colors;
  }

  void _handleTap(String id, String countryName, TapUpDetails tapDetails) {
    Country? selected;
    for (final country in passportCountries) {
      if (country.code.toLowerCase() == id.toLowerCase()) {
        selected = country;
        break;
      }
    }
    if (selected == null) return;
    setState(() => _selectedCode = id.toLowerCase());
    widget.onCountryTap(selected);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 5, 16, 10),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE7F3EF), Color(0xFFF7F4E8)],
        ),
        borderRadius: BorderRadius.circular(27),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: RotaShadows.soft(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: RotaColors.ink,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.public_rounded,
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
                      'Etkileşimli Dünya Haritası',
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: RotaColors.ink,
                      ),
                    ),
                    Text(
                      'Yakınlaştır, bir ülkeye dokun ve keşfet',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: RotaColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '1×—6×',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: RotaColors.inkSoft,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Container(
              height: 205,
              color: const Color(0xFFDCECE8),
              padding: const EdgeInsets.all(7),
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 6,
                boundaryMargin: const EdgeInsets.all(80),
                child: SimpleMap(
                  instructions: SMapWorld.instructions,
                  defaultColor: const Color(0xFFCAD9D5),
                  colors: _mapColors(),
                  callback: _handleTap,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 11,
            runSpacing: 7,
            children: const [
              _MapLegend(color: Color(0xFF3F7D78), label: 'Avrupa'),
              _MapLegend(color: Color(0xFFD29B55), label: 'Asya'),
              _MapLegend(color: Color(0xFFB96E4A), label: 'Afrika'),
              _MapLegend(color: Color(0xFF5C88B7), label: 'Amerika'),
              _MapLegend(color: Color(0xFF9274B4), label: 'Okyanusya'),
            ],
          ),
        ],
      ),
    );
  }
}

class _MapLegend extends StatelessWidget {
  final Color color;
  final String label;

  const _MapLegend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            color: RotaColors.textMuted,
          ),
        ),
      ],
    );
  }
}

class _WorldSummary extends StatelessWidget {
  final int countryCount;
  final int continentCount;

  const _WorldSummary({
    required this.countryCount,
    required this.continentCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 2, 16, 2),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE0E7E3)),
      ),
      child: Row(
        children: [
          _SummaryItem(
            icon: Icons.flag_rounded,
            value: '$countryCount',
            label: 'ülke',
          ),
          const _SummaryDivider(),
          _SummaryItem(
            icon: Icons.language_rounded,
            value: '$continentCount',
            label: 'kıta',
          ),
          const _SummaryDivider(),
          const _SummaryItem(
            icon: Icons.menu_book_rounded,
            value: 'Tek',
            label: 'rehber',
          ),
        ],
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _SummaryItem({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: RotaColors.forest),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: GoogleFonts.outfit(
                  fontSize: 15,
                  height: 1,
                  fontWeight: FontWeight.w900,
                  color: RotaColors.ink,
                ),
              ),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 9,
                  color: RotaColors.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryDivider extends StatelessWidget {
  const _SummaryDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 30, color: const Color(0xFFE0E7E3));
  }
}

class _CountryExplorerCard extends StatelessWidget {
  final Country country;
  final VoidCallback onTap;

  const _CountryExplorerCard({required this.country, required this.onTap});

  static Color _color(String continent) =>
      _WorldExplorerMapState._continentColor(continent);

  @override
  Widget build(BuildContext context) {
    final info = getCountrySocialInfo(country.code);
    final accent = _color(country.continent);
    final capital = info.capital == '-' ? 'Genel ülke rehberi' : info.capital;

    return AnimatedBuilder(
      animation: MemoryStore.instance,
      builder: (context, _) {
        final memoryCount = MemoryStore.instance
            .forCountry(country.code)
            .length;
        return Padding(
          padding: const EdgeInsets.only(bottom: 11),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(20),
              child: Ink(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: accent.withValues(alpha: 0.15)),
                  boxShadow: [
                    BoxShadow(
                      color: RotaColors.ink.withValues(alpha: 0.055),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            accent.withValues(alpha: 0.2),
                            accent.withValues(alpha: 0.07),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        country.flag,
                        style: const TextStyle(fontSize: 30),
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            country.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: RotaColors.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.public_rounded,
                                size: 13,
                                color: accent,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  '${country.continent} • $capital',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: RotaColors.textMuted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              _GuideChip(
                                icon: Icons.restaurant_rounded,
                                label: 'Lezzetler',
                                color: accent,
                              ),
                              const SizedBox(width: 6),
                              _GuideChip(
                                icon: Icons.place_rounded,
                                label: 'Rotalar',
                                color: accent,
                              ),
                              if (memoryCount > 0) ...[
                                const SizedBox(width: 6),
                                _GuideChip(
                                  icon: Icons.auto_awesome_rounded,
                                  label: '$memoryCount anı',
                                  color: RotaColors.terracotta,
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _GuideChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _GuideChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyCountrySearch extends StatelessWidget {
  const _EmptyCountrySearch();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.travel_explore_rounded,
              size: 54,
              color: RotaColors.sage,
            ),
            const SizedBox(height: 12),
            Text(
              'Bu aramaya uygun ülke bulunamadı',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: RotaColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
