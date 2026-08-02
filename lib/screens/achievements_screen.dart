import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/travel_achievement.dart';
import '../services/memory_store.dart';
import '../services/scratch_map_store.dart';
import '../theme/rota_theme.dart';

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  AchievementCategory? _filter;

  Set<int> get _provinces => {
    ...ScratchMapStore.instance.provincePlates,
    ...MemoryStore.instance.visitedProvincePlates,
  };

  Set<String> get _countries => {
    ...ScratchMapStore.instance.countryCodes,
    ...MemoryStore.instance.visitedCountryCodes,
    if (_provinces.isNotEmpty) 'TR',
  };

  @override
  Widget build(BuildContext context) {
    final travelData = Listenable.merge([
      MemoryStore.instance,
      ScratchMapStore.instance,
    ]);
    return Scaffold(
      backgroundColor: RotaColors.cream,
      appBar: AppBar(title: const Text('Rota Rozetleri')),
      body: AnimatedBuilder(
        animation: travelData,
        builder: (context, _) {
          final stats = TravelStats.fromTravelData(
            memories: MemoryStore.instance.memories,
            provincePlates: _provinces,
            countryCodes: _countries,
          );
          final unlocked = AchievementCatalog.all
              .where((achievement) => achievement.isUnlocked(stats))
              .length;
          final badges =
              AchievementCatalog.all
                  .where(
                    (achievement) =>
                        _filter == null || achievement.category == _filter,
                  )
                  .toList()
                ..sort((a, b) {
                  final unlockedOrder = (b.isUnlocked(stats) ? 1 : 0).compareTo(
                    a.isUnlocked(stats) ? 1 : 0,
                  );
                  if (unlockedOrder != 0) return unlockedOrder;
                  return b.progress(stats).compareTo(a.progress(stats));
                });
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _Summary(unlocked: unlocked)),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 58,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 8,
                    ),
                    scrollDirection: Axis.horizontal,
                    children: [
                      _FilterChip(
                        label: 'Tümü',
                        selected: _filter == null,
                        onTap: () => setState(() => _filter = null),
                      ),
                      ...AchievementCategory.values.map(
                        (category) => _FilterChip(
                          label: _categoryName(category),
                          selected: _filter == category,
                          onTap: () => setState(() => _filter = category),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 30),
                sliver: SliverGrid.builder(
                  itemCount: badges.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.96,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemBuilder: (context, index) => _AchievementCard(
                    achievement: badges[index],
                    stats: stats,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  final int unlocked;
  const _Summary({required this.unlocked});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 10, 18, 8),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [RotaColors.ink, RotaColors.inkSoft],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: RotaShadows.soft(),
      ),
      child: Row(
        children: [
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              color: RotaColors.gold.withValues(alpha: .16),
              shape: BoxShape.circle,
              border: Border.all(color: RotaColors.gold, width: 2),
            ),
            child: const Icon(
              Icons.workspace_premium_rounded,
              size: 37,
              color: RotaColors.gold,
            ),
          ),
          const SizedBox(width: 17),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$unlocked / 100 rozet',
                  style: GoogleFonts.outfit(
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  unlocked == 100
                      ? 'Tüm rota başarılarını tamamladın.'
                      : 'Her gezi, yeni bir rozete yaklaştırır.',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    height: 1.35,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: LinearProgressIndicator(
                    value: unlocked / 100,
                    minHeight: 7,
                    backgroundColor: Colors.white12,
                    valueColor: const AlwaysStoppedAnimation(RotaColors.gold),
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

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChip({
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
      selectedColor: RotaColors.ink,
      backgroundColor: RotaColors.paper,
      labelStyle: GoogleFonts.inter(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        color: selected ? Colors.white : RotaColors.textMuted,
      ),
      side: BorderSide(color: selected ? RotaColors.ink : RotaColors.mist),
      showCheckmark: false,
    ),
  );
}

class _AchievementCard extends StatelessWidget {
  final TravelAchievement achievement;
  final TravelStats stats;
  const _AchievementCard({required this.achievement, required this.stats});

  @override
  Widget build(BuildContext context) {
    final unlocked = achievement.isUnlocked(stats);
    final current = achievement.current(stats);
    final progress = achievement.progress(stats);
    final accent = _categoryColor(achievement.category);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => _showDetails(context, unlocked, current, progress, accent),
        child: Ink(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: unlocked ? RotaColors.ink : RotaColors.paper,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: unlocked ? accent.withValues(alpha: .8) : RotaColors.mist,
            ),
            boxShadow: unlocked ? RotaShadows.soft(accent) : const [],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 43,
                    height: 43,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: unlocked ? .2 : .12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      unlocked
                          ? _categoryIcon(achievement.category)
                          : Icons.lock_outline_rounded,
                      color: unlocked ? accent : RotaColors.textMuted,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    unlocked ? 'AÇILDI' : '$current/${achievement.target}',
                    style: GoogleFonts.inter(
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      color: unlocked ? RotaColors.gold : RotaColors.textMuted,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                achievement.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  height: 1.05,
                  fontWeight: FontWeight.w900,
                  color: unlocked ? Colors.white : RotaColors.ink,
                ),
              ),
              const SizedBox(height: 9),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: unlocked ? Colors.white12 : RotaColors.mist,
                  valueColor: AlwaysStoppedAnimation(
                    unlocked ? RotaColors.gold : accent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDetails(
    BuildContext context,
    bool unlocked,
    int current,
    double progress,
    Color accent,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: RotaColors.paper,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: accent.withValues(alpha: .14),
              child: Icon(
                _categoryIcon(achievement.category),
                size: 32,
                color: accent,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              achievement.title,
              style: GoogleFonts.outfit(
                fontSize: 23,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              achievement.description,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                color: RotaColors.textMuted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),
            LinearProgressIndicator(
              value: progress,
              minHeight: 9,
              borderRadius: BorderRadius.circular(10),
              backgroundColor: RotaColors.mist,
              valueColor: AlwaysStoppedAnimation(accent),
            ),
            const SizedBox(height: 9),
            Text(
              unlocked
                  ? 'Rozet kazanıldı'
                  : '$current / ${achievement.target} tamamlandı',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _categoryName(AchievementCategory category) => switch (category) {
  AchievementCategory.turkey => 'Türkiye',
  AchievementCategory.world => 'Dünya',
  AchievementCategory.memories => 'Anılar',
  AchievementCategory.media => 'Medya',
  AchievementCategory.discovery => 'Keşif',
};

IconData _categoryIcon(AchievementCategory category) => switch (category) {
  AchievementCategory.turkey => Icons.location_city_rounded,
  AchievementCategory.world => Icons.public_rounded,
  AchievementCategory.memories => Icons.auto_stories_rounded,
  AchievementCategory.media => Icons.camera_alt_rounded,
  AchievementCategory.discovery => Icons.explore_rounded,
};

Color _categoryColor(AchievementCategory category) => switch (category) {
  AchievementCategory.turkey => const Color(0xFF66A86B),
  AchievementCategory.world => const Color(0xFF60A5C4),
  AchievementCategory.memories => const Color(0xFFE7A667),
  AchievementCategory.media => const Color(0xFFC58BC4),
  AchievementCategory.discovery => RotaColors.gold,
};
