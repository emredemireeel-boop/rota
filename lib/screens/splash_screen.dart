import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../data/passport_data.dart';
import '../models/travel_achievement.dart';
import '../services/memory_store.dart';
import '../services/scratch_map_store.dart';
import '../theme/rota_theme.dart';
import '../widgets/rota_banner_ad.dart';
import 'media_map_screen.dart';
import 'memories_screen.dart';
import 'achievements_screen.dart';
import 'nearby_explore_screen.dart';
import 'passport_visa_assistant_screen.dart';
import 'scratch_map_screen.dart';
import 'turkey_screen.dart';
import 'world_explorer_screen.dart';
import 'world_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance;
  late final Listenable _travelData;

  static const _dailyRoutes =
      <({String title, String subtitle, IconData icon})>[
        (
          title: 'Ege kıyılarında gün batımı',
          subtitle: 'İzmir, Aydın ve Muğla rotanı tamamla',
          icon: Icons.wb_twilight_rounded,
        ),
        (
          title: 'Tarihin izinde',
          subtitle: 'Bir şehir seç, ilk anını haritaya bırak',
          icon: Icons.account_balance_rounded,
        ),
        (
          title: 'Yeni bir rotaya merhaba',
          subtitle: 'Dünya haritasından sıradaki rotanı keşfet',
          icon: Icons.flight_takeoff_rounded,
        ),
        (
          title: 'Doğaya kaçış',
          subtitle: 'Yeşil bir rota seç ve Gez Kazı haritanı büyüt',
          icon: Icons.forest_rounded,
        ),
      ];

  @override
  void initState() {
    super.initState();
    _travelData = Listenable.merge([
      MemoryStore.instance,
      ScratchMapStore.instance,
    ]);
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  void _goTo(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  Set<int> get _provincePlates => {
    ...ScratchMapStore.instance.provincePlates,
    ...MemoryStore.instance.visitedProvincePlates,
  };

  Set<String> get _countryCodes {
    final countries = {
      ...ScratchMapStore.instance.countryCodes,
      ...MemoryStore.instance.visitedCountryCodes,
    };
    if (_provincePlates.isNotEmpty) countries.add('TR');
    return countries;
  }

  void _showInfo() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: RotaColors.paper,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Yolculuğun artık tek yerde',
              style: GoogleFonts.dmSerifDisplay(
                fontSize: 28,
                color: RotaColors.ink,
              ),
            ),
            const SizedBox(height: 12),
            const _InfoRow(
              icon: Icons.auto_awesome_rounded,
              title: 'Gez Kazı',
              text: 'Gezdiğin il ve ülkeleri yeşile çevir.',
            ),
            const _InfoRow(
              icon: Icons.photo_library_rounded,
              title: 'Medya Haritam',
              text: 'Fotoğraf ve videolarını konumunda biriktir.',
            ),
            const _InfoRow(
              icon: Icons.shield_outlined,
              title: 'Cihazında güvende',
              text: 'Fotoğraf, video ve gezi anıların yalnızca kendi cihazında saklanır.',
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RotaColors.cream,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const RotaBannerAd(),
          _HomeNavigation(onOpen: _goTo),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: AnimatedBuilder(
          animation: Listenable.merge([_entrance, _travelData]),
          builder: (context, _) {
            final animation = CurvedAnimation(
              parent: _entrance,
              curve: Curves.easeOutCubic,
            );
            final memories = MemoryStore.instance.memories;
            final provinces = _provincePlates;
            final countries = _countryCodes;
            final stats = TravelStats.fromTravelData(
              memories: memories,
              provincePlates: provinces,
              countryCodes: countries,
            );
            final unlockedBadges = AchievementCatalog.all
                .where((achievement) => achievement.isUnlocked(stats))
                .length;
            final route =
                _dailyRoutes[DateTime.now().day % _dailyRoutes.length];
            return FadeTransition(
              opacity: animation,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 34),
                children: [
                  _HomeHeader(onInfo: _showInfo),
                  const SizedBox(height: 18),
                  _HeroMap(
                    provinceCount: provinces.length,
                    countryCount: countries.length,
                    memoryCount: memories.length,
                    onTap: () => _goTo(const MediaMapScreen()),
                  ),
                  const SizedBox(height: 16),
                  _JourneyPulse(
                    stats: stats,
                    unlockedBadges: unlockedBadges,
                    onTap: () => _goTo(const AchievementsScreen()),
                  ),
                  const SizedBox(height: 22),
                  _SmartJourneyHub(
                    onNearby: () => _goTo(const NearbyExploreScreen()),
                    onVisa: () => _goTo(const PassportVisaAssistantScreen()),
                  ),
                  const SizedBox(height: 24),
                  const _SectionTitle(
                    eyebrow: 'KEŞFET',
                    title: 'Rotanı nerede büyüteceksin?',
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _DestinationCard(
                          image: 'assets/images/rota_turkiye_card.png',
                          title: 'Türkiye',
                          subtitle: '${provinces.length} / 81 il',
                          icon: Icons.location_on_rounded,
                          onTap: () => _goTo(const TurkeyScreen()),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _DestinationCard(
                          image: 'assets/images/rota_dunya_card.png',
                          title: 'Dünya',
                          subtitle: '${passportCountries.length} ülke rehberi',
                          icon: Icons.public_rounded,
                          onTap: () => _goTo(const WorldExplorerScreen()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _PassportPowerFeature(
                    onTap: () => _goTo(const WorldScreen()),
                  ),
                  const SizedBox(height: 18),
                  _ScratchFeature(
                    provinceCount: provinces.length,
                    countryCount: countries.length,
                    onTap: () => _goTo(const ScratchMapScreen()),
                  ),
                  const SizedBox(height: 24),
                  const _SectionTitle(
                    eyebrow: 'SEYAHAT ÖZETİ',
                    title: 'Biriktirdiğin izler',
                  ),
                  const SizedBox(height: 12),
                  _StatsRow(
                    provinceCount: provinces.length,
                    countryCount: countries.length,
                    memoryCount: memories.length,
                    favoriteCount: MemoryStore.instance.favoriteCount,
                  ),
                  const SizedBox(height: 20),
                  _DailyRouteCard(
                    route: route,
                    completed: math.min(provinces.length + countries.length, 3),
                    onTap: () => _goTo(const ScratchMapScreen()),
                  ),
                  const SizedBox(height: 20),
                  _MediaFeature(
                    memoryCount: memories.length,
                    favoriteCount: MemoryStore.instance.favoriteCount,
                    onTap: () => _goTo(const MediaMapScreen()),
                  ),
                  const SizedBox(height: 24),
                  _Achievements(
                    stats: stats,
                    onTap: () => _goTo(const AchievementsScreen()),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  final VoidCallback onInfo;

  const _HomeHeader({required this.onInfo});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const _RotaLogoMark(size: 54),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Rota Dünya',
                style: GoogleFonts.dmSerifDisplay(
                  fontSize: 29,
                  height: 1,
                  color: RotaColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Anılarını haritada biriktir',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: RotaColors.forest,
                ),
              ),
            ],
          ),
        ),
        IconButton.filledTonal(
          onPressed: onInfo,
          tooltip: 'Rota Dünya hakkında',
          style: IconButton.styleFrom(
            backgroundColor: RotaColors.paper,
            foregroundColor: RotaColors.ink,
          ),
          icon: const Icon(Icons.tune_rounded),
        ),
      ],
    );
  }
}

/// Ana sayfada her ekran yoğunluğunda keskin kalan kod tabanlı logo işareti.
class _RotaLogoMark extends StatelessWidget {
  final double size;

  const _RotaLogoMark({required this.size});

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0B4A4C), Color(0xFF062E32)],
          ),
          borderRadius: BorderRadius.circular(size * 0.31),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.75),
            width: 1,
          ),
          boxShadow: RotaShadows.soft(),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: size * 0.69,
              height: size * 0.69,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.94),
                  width: size * 0.055,
                ),
              ),
            ),
            Transform.rotate(
              angle: math.pi / 4,
              child: Icon(
                Icons.navigation_rounded,
                size: size * 0.53,
                color: Colors.white,
              ),
            ),
            Positioned(
              right: size * 0.12,
              top: size * 0.10,
              child: Transform.rotate(
                angle: math.pi / 4,
                child: Icon(
                  Icons.change_history_rounded,
                  size: size * 0.25,
                  color: const Color(0xFF70A96D),
                ),
              ),
            ),
            Positioned(
              left: size * 0.11,
              bottom: size * 0.10,
              child: Transform.rotate(
                angle: -math.pi * 0.76,
                child: Icon(
                  Icons.change_history_rounded,
                  size: size * 0.23,
                  color: const Color(0xFF70A96D),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroMap extends StatelessWidget {
  final int provinceCount;
  final int countryCount;
  final int memoryCount;
  final VoidCallback onTap;

  const _HeroMap({
    required this.provinceCount,
    required this.countryCount,
    required this.memoryCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Medya haritamı aç',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 244,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            boxShadow: RotaShadows.soft(),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/images/rota_world_hero.png',
                fit: BoxFit.cover,
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Color(0xE6073032)],
                    stops: [0.28, 1],
                  ),
                ),
              ),
              Positioned(
                top: 16,
                left: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: RotaColors.paper.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.explore_rounded,
                        size: 16,
                        color: RotaColors.forest,
                      ),
                      SizedBox(width: 5),
                      Text(
                        'CANLI ROTA PANOSU',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.7,
                          color: RotaColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 18,
                right: 18,
                bottom: 17,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      memoryCount == 0
                          ? 'İlk anın için dünya hazır'
                          : '$memoryCount anı, tek bir büyük hikâye',
                      style: GoogleFonts.dmSerifDisplay(
                        fontSize: 25,
                        height: 1.08,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _HeroStat(value: '$provinceCount', label: 'il'),
                        const _HeroDivider(),
                        _HeroStat(value: '$countryCount', label: 'ülke'),
                        const _HeroDivider(),
                        _HeroStat(value: '$memoryCount', label: 'anı'),
                        const Spacer(),
                        const CircleAvatar(
                          radius: 19,
                          backgroundColor: RotaColors.gold,
                          foregroundColor: RotaColors.ink,
                          child: Icon(Icons.arrow_outward_rounded, size: 20),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  final String value;
  final String label;

  const _HeroStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        text: value,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        children: [
          TextSpan(
            text: ' $label',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.72),
            ),
          ),
        ],
      ),
      style: const TextStyle(color: Colors.white),
    );
  }
}

class _HeroDivider extends StatelessWidget {
  const _HeroDivider();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 17,
    margin: const EdgeInsets.symmetric(horizontal: 10),
    color: Colors.white.withValues(alpha: 0.25),
  );
}

class _JourneyPulse extends StatelessWidget {
  final TravelStats stats;
  final int unlockedBadges;
  final VoidCallback onTap;

  const _JourneyPulse({
    required this.stats,
    required this.unlockedBadges,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final level = unlockedBadges ~/ 5 + 1;
    final levelProgress = (unlockedBadges % 5) / 5;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: RotaColors.paper,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: RotaColors.mist),
          ),
          child: Row(
            children: [
              Container(
                width: 47,
                height: 47,
                decoration: BoxDecoration(
                  color: RotaColors.gold.withValues(alpha: .18),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    '$level',
                    style: GoogleFonts.outfit(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      color: RotaColors.ink,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Gezgin seviyesi $level',
                          style: GoogleFonts.outfit(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: RotaColors.ink,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '$unlockedBadges/100',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: RotaColors.forest,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: levelProgress,
                        minHeight: 6,
                        backgroundColor: RotaColors.mist,
                        valueColor: const AlwaysStoppedAnimation(
                          RotaColors.gold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${stats.provinceCount} il • ${stats.countryCount} ülke • ${stats.memoryCount} anı',
                      style: GoogleFonts.inter(
                        fontSize: 9,
                        color: RotaColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 7),
              const Icon(Icons.chevron_right_rounded, color: RotaColors.ink),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmartJourneyHub extends StatelessWidget {
  final VoidCallback onNearby;
  final VoidCallback onVisa;

  const _SmartJourneyHub({required this.onNearby, required this.onVisa});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle(
          eyebrow: 'ROTA MERKEZİ',
          title: 'Yolculuğunu akıllı planla',
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _SmartAction(
                title: 'Yakınımda\nKeşfet',
                subtitle: 'GPS ile rota bul',
                icon: Icons.near_me_rounded,
                colors: const [Color(0xFF225A50), Color(0xFF3E8260)],
                onTap: onNearby,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: _SmartAction(
                title: 'Pasaport ve\nVize Asistanı',
                subtitle: 'Hazırlığını tamamla',
                icon: Icons.assistant_navigation,
                colors: const [Color(0xFF1A3344), Color(0xFF315A70)],
                onTap: onVisa,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SmartAction extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback onTap;

  const _SmartAction({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(23),
      child: Ink(
        height: 142,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
          borderRadius: BorderRadius.circular(23),
          boxShadow: RotaShadows.soft(colors.first),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .13),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 22, color: RotaColors.gold),
                ),
                const Spacer(),
                const Icon(
                  Icons.arrow_outward_rounded,
                  size: 19,
                  color: Colors.white70,
                ),
              ],
            ),
            const Spacer(),
            Text(
              title,
              style: GoogleFonts.outfit(
                fontSize: 17,
                height: 1.05,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              subtitle,
              maxLines: 1,
              style: GoogleFonts.inter(fontSize: 9, color: Colors.white60),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  final String eyebrow;
  final String title;

  const _SectionTitle({required this.eyebrow, required this.title});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow,
          style: GoogleFonts.inter(
            fontSize: 10,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.3,
            color: RotaColors.forest,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          title,
          style: GoogleFonts.dmSerifDisplay(
            fontSize: 25,
            height: 1.1,
            color: RotaColors.ink,
          ),
        ),
      ],
    );
  }
}

class _DestinationCard extends StatelessWidget {
  final String image;
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _DestinationCard({
    required this.image,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(25),
        child: Ink(
          height: 205,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(25),
            image: DecorationImage(image: AssetImage(image), fit: BoxFit.cover),
            boxShadow: RotaShadows.soft(),
          ),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(25),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Color(0xF2073536)],
                stops: [0.38, 1],
              ),
            ),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Spacer(),
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: RotaColors.forest,
                  ),
                  child: Icon(icon, color: Colors.white, size: 18),
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  style: GoogleFonts.dmSerifDisplay(
                    fontSize: 24,
                    height: 1,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.8),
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

class _PassportPowerFeature extends StatelessWidget {
  final VoidCallback onTap;

  const _PassportPowerFeature({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(26),
        child: Ink(
          height: 154,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            image: const DecorationImage(
              image: AssetImage('assets/images/rota_passport_card.png'),
              fit: BoxFit.cover,
            ),
            boxShadow: RotaShadows.soft(const Color(0xFF4D1323)),
          ),
          child: Ink(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xF2073536),
                  Color(0x8C073536),
                  Colors.transparent,
                ],
                stops: [0, 0.57, 1],
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 7,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 37,
                        height: 37,
                        decoration: BoxDecoration(
                          color: const Color(0xFF8E263C),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: RotaColors.gold.withValues(alpha: 0.65),
                          ),
                        ),
                        child: const Icon(
                          Icons.badge_rounded,
                          color: Color(0xFFFFE4A6),
                          size: 19,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Pasaportun Gücü',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.dmSerifDisplay(
                          fontSize: 25,
                          height: 1,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Vize haritası • Mobilite ve rota analizi',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Colors.white.withValues(alpha: 0.82),
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(flex: 3),
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.arrow_forward_rounded,
                    color: RotaColors.ink,
                    size: 19,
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

class _ScratchFeature extends StatelessWidget {
  final int provinceCount;
  final int countryCount;
  final VoidCallback onTap;

  const _ScratchFeature({
    required this.provinceCount,
    required this.countryCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(26),
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFE7EEDA), Color(0xFFF9F2D9)],
            ),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: RotaColors.sage.withValues(alpha: 0.4)),
            boxShadow: RotaShadows.soft(RotaColors.forest),
          ),
          child: Row(
            children: [
              Container(
                width: 65,
                height: 65,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: RotaColors.forest,
                  border: Border.all(color: RotaColors.paper, width: 5),
                ),
                child: const Icon(
                  Icons.eco_rounded,
                  color: RotaColors.cream,
                  size: 31,
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Gez Kazı',
                      style: GoogleFonts.dmSerifDisplay(
                        fontSize: 27,
                        height: 1,
                        color: RotaColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      provinceCount + countryCount == 0
                          ? 'Gezdiğin yerleri yeşile çevir'
                          : '$provinceCount il ve $countryCount ülke yeşillendi',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: RotaColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_rounded, color: RotaColors.ink),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  final int provinceCount;
  final int countryCount;
  final int memoryCount;
  final int favoriteCount;

  const _StatsRow({
    required this.provinceCount,
    required this.countryCount,
    required this.memoryCount,
    required this.favoriteCount,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatTile(
            value: '$provinceCount',
            label: 'İl',
            icon: Icons.map_rounded,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatTile(
            value: '$countryCount',
            label: 'Ülke',
            icon: Icons.public_rounded,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatTile(
            value: '$memoryCount',
            label: 'Anı',
            icon: Icons.photo_rounded,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatTile(
            value: '$favoriteCount',
            label: 'Favori',
            icon: Icons.favorite_rounded,
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;

  const _StatTile({
    required this.value,
    required this.label,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 5),
      decoration: BoxDecoration(
        color: RotaColors.paper,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: RotaColors.mist),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: RotaColors.forest),
          const SizedBox(height: 5),
          Text(
            value,
            style: GoogleFonts.outfit(
              fontSize: 19,
              height: 1,
              fontWeight: FontWeight.w900,
              color: RotaColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: RotaColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyRouteCard extends StatelessWidget {
  final ({String title, String subtitle, IconData icon}) route;
  final int completed;
  final VoidCallback onTap;

  const _DailyRouteCard({
    required this.route,
    required this.completed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: RotaColors.ink,
        borderRadius: BorderRadius.circular(24),
        boxShadow: RotaShadows.soft(),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(route.icon, color: RotaColors.gold),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GÜNÜN ROTA FİKRİ',
                  style: GoogleFonts.inter(
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                    color: RotaColors.gold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  route.title,
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  route.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    height: 1.3,
                    color: Colors.white.withValues(alpha: 0.66),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onTap,
            color: Colors.white,
            icon: const Icon(Icons.arrow_outward_rounded),
          ),
        ],
      ),
    );
  }
}

class _MediaFeature extends StatelessWidget {
  final int memoryCount;
  final int favoriteCount;
  final VoidCallback onTap;

  const _MediaFeature({
    required this.memoryCount,
    required this.favoriteCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: RotaColors.paper,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: RotaColors.mist),
          ),
          child: Row(
            children: [
              Container(
                width: 53,
                height: 53,
                decoration: BoxDecoration(
                  color: RotaColors.sea,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.add_a_photo_rounded,
                  color: RotaColors.ink,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Medya Haritam',
                      style: GoogleFonts.outfit(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: RotaColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      memoryCount == 0
                          ? 'Fotoğraf ve videonu konumuna bırak'
                          : '$memoryCount anı • $favoriteCount favori',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: RotaColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: RotaColors.ink),
            ],
          ),
        ),
      ),
    );
  }
}

class _Achievements extends StatelessWidget {
  final TravelStats stats;
  final VoidCallback onTap;

  const _Achievements({required this.stats, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final unlocked = AchievementCatalog.all
        .where((achievement) => achievement.isUnlocked(stats))
        .length;
    final preview = AchievementCatalog.all.toList()
      ..sort((a, b) {
        final unlockedOrder = (b.isUnlocked(stats) ? 1 : 0).compareTo(
          a.isUnlocked(stats) ? 1 : 0,
        );
        if (unlockedOrder != 0) return unlockedOrder;
        return b.progress(stats).compareTo(a.progress(stats));
      });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const Expanded(
              child: _SectionTitle(
                eyebrow: 'ROTA ROZETLERİ',
                title: '100 yolculuk başarısı',
              ),
            ),
            TextButton(onPressed: onTap, child: const Text('Tümünü gör')),
          ],
        ),
        const SizedBox(height: 12),
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(24),
            child: Ink(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                color: RotaColors.ink,
                borderRadius: BorderRadius.circular(24),
                boxShadow: RotaShadows.soft(),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 47,
                        height: 47,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: RotaColors.gold.withValues(alpha: .16),
                        ),
                        child: const Icon(
                          Icons.workspace_premium_rounded,
                          color: RotaColors.gold,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$unlocked rozet açıldı',
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${100 - unlocked} yeni başarı seni bekliyor',
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                color: Colors.white60,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '$unlocked%',
                        style: GoogleFonts.outfit(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: RotaColors.gold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: unlocked / 100,
                      minHeight: 7,
                      backgroundColor: Colors.white12,
                      valueColor: const AlwaysStoppedAnimation(RotaColors.gold),
                    ),
                  ),
                  const SizedBox(height: 15),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: preview.take(5).map((achievement) {
                      final isUnlocked = achievement.isUnlocked(stats);
                      return Tooltip(
                        message: achievement.title,
                        child: Container(
                          width: 45,
                          height: 45,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isUnlocked
                                ? RotaColors.gold.withValues(alpha: .18)
                                : Colors.white.withValues(alpha: .06),
                            border: Border.all(
                              color: isUnlocked
                                  ? RotaColors.gold
                                  : Colors.white12,
                            ),
                          ),
                          child: Icon(
                            isUnlocked
                                ? Icons.emoji_events_rounded
                                : Icons.lock_outline_rounded,
                            size: 20,
                            color: isUnlocked
                                ? RotaColors.gold
                                : Colors.white30,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _HomeNavigation extends StatelessWidget {
  final void Function(Widget) onOpen;

  const _HomeNavigation({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: RotaColors.paper,
      elevation: 14,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(
            children: [
              const Expanded(
                child: _NavItem(
                  icon: Icons.explore_rounded,
                  label: 'Keşfet',
                  selected: true,
                ),
              ),
              Expanded(
                child: _NavItem(
                  icon: Icons.map_outlined,
                  label: 'Harita',
                  onTap: () => onOpen(const ScratchMapScreen()),
                ),
              ),
              Expanded(
                child: _NavItem(
                  icon: Icons.favorite_border_rounded,
                  label: 'Anılar',
                  onTap: () => onOpen(const MemoriesScreen()),
                ),
              ),
              Expanded(
                child: _NavItem(
                  icon: Icons.workspace_premium_outlined,
                  label: 'Rozetler',
                  onTap: () => onOpen(const AchievementsScreen()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: selected ? RotaColors.ink : RotaColors.textMuted),
          const SizedBox(height: 3),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
              color: selected ? RotaColors.ink : RotaColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;

  const _InfoRow({required this.icon, required this.title, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: RotaColors.mist,
            foregroundColor: RotaColors.forest,
            child: Icon(icon, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  text,
                  style: const TextStyle(
                    fontSize: 12,
                    color: RotaColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
