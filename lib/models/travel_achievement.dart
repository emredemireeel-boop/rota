import '../data/turkey_data.dart';
import 'travel_memory.dart';

enum AchievementCategory { turkey, world, memories, media, discovery }

enum AchievementMetric {
  provinces,
  countries,
  memories,
  photos,
  videos,
  favorites,
  uniqueLocations,
  geotaggedMemories,
  turkeyRegions,
}

class TravelStats {
  final int provinceCount;
  final int countryCount;
  final int memoryCount;
  final int photoCount;
  final int videoCount;
  final int favoriteCount;
  final int uniqueLocationCount;
  final int geotaggedMemoryCount;
  final int turkeyRegionCount;

  const TravelStats({
    required this.provinceCount,
    required this.countryCount,
    required this.memoryCount,
    required this.photoCount,
    required this.videoCount,
    required this.favoriteCount,
    required this.uniqueLocationCount,
    required this.geotaggedMemoryCount,
    required this.turkeyRegionCount,
  });

  factory TravelStats.fromTravelData({
    required Iterable<TravelMemory> memories,
    required Set<int> provincePlates,
    required Set<String> countryCodes,
  }) {
    final items = memories.toList(growable: false);
    final regions = turkeyProvinces
        .where((province) => provincePlates.contains(province.plateCode))
        .map((province) => province.region)
        .toSet();
    return TravelStats(
      provinceCount: provincePlates.length,
      countryCount: countryCodes.length,
      memoryCount: items.length,
      photoCount: items
          .where((memory) => memory.mediaType == TravelMediaType.image)
          .length,
      videoCount: items
          .where((memory) => memory.mediaType == TravelMediaType.video)
          .length,
      favoriteCount: items.where((memory) => memory.isFavorite).length,
      uniqueLocationCount: items
          .map((memory) => memory.locationKey)
          .toSet()
          .length,
      geotaggedMemoryCount: items
          .where((memory) => memory.hasCoordinates)
          .length,
      turkeyRegionCount: regions.length,
    );
  }

  int valueFor(AchievementMetric metric) => switch (metric) {
    AchievementMetric.provinces => provinceCount,
    AchievementMetric.countries => countryCount,
    AchievementMetric.memories => memoryCount,
    AchievementMetric.photos => photoCount,
    AchievementMetric.videos => videoCount,
    AchievementMetric.favorites => favoriteCount,
    AchievementMetric.uniqueLocations => uniqueLocationCount,
    AchievementMetric.geotaggedMemories => geotaggedMemoryCount,
    AchievementMetric.turkeyRegions => turkeyRegionCount,
  };
}

class TravelAchievement {
  final String id;
  final String title;
  final String description;
  final AchievementCategory category;
  final AchievementMetric metric;
  final int target;

  const TravelAchievement({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.metric,
    required this.target,
  });

  int current(TravelStats stats) => stats.valueFor(metric);
  bool isUnlocked(TravelStats stats) => current(stats) >= target;
  double progress(TravelStats stats) => (current(stats) / target).clamp(0, 1);
}

abstract final class AchievementCatalog {
  static final List<TravelAchievement> all = <TravelAchievement>[
    ..._series(
      id: 'province',
      title: 'Şehir Kaşifi',
      description: (target) => '$target farklı ili gezi haritanda işaretle.',
      category: AchievementCategory.turkey,
      metric: AchievementMetric.provinces,
      targets: const [
        1,
        2,
        3,
        5,
        7,
        10,
        12,
        15,
        18,
        20,
        25,
        30,
        35,
        40,
        45,
        50,
        60,
        70,
        75,
        81,
      ],
    ),
    ..._series(
      id: 'country',
      title: 'Dünya Gezgini',
      description: (target) =>
          '$target farklı ülkeyi dünya haritanda işaretle.',
      category: AchievementCategory.world,
      metric: AchievementMetric.countries,
      targets: const [
        1,
        2,
        3,
        5,
        7,
        10,
        12,
        15,
        20,
        25,
        30,
        35,
        40,
        50,
        60,
        75,
        90,
        110,
        140,
        190,
      ],
    ),
    ..._series(
      id: 'memory',
      title: 'Anı Koleksiyoncusu',
      description: (target) => 'Medya haritana $target anı ekle.',
      category: AchievementCategory.memories,
      metric: AchievementMetric.memories,
      targets: const [1, 2, 3, 5, 7, 10, 15, 20, 25, 30, 40, 50, 75, 100, 200],
    ),
    ..._series(
      id: 'photo',
      title: 'Rota Fotoğrafçısı',
      description: (target) => '$target fotoğrafı konumuyla birlikte kaydet.',
      category: AchievementCategory.media,
      metric: AchievementMetric.photos,
      targets: const [1, 3, 5, 10, 20, 30, 50, 75, 100, 250],
    ),
    ..._series(
      id: 'video',
      title: 'Hareketli Hatıralar',
      description: (target) => '$target gezi videosunu arşivine ekle.',
      category: AchievementCategory.media,
      metric: AchievementMetric.videos,
      targets: const [1, 2, 3, 5, 10, 20, 35, 50],
    ),
    ..._series(
      id: 'favorite',
      title: 'Kalpten Rotalar',
      description: (target) => '$target anını favorilerine ekle.',
      category: AchievementCategory.memories,
      metric: AchievementMetric.favorites,
      targets: const [1, 2, 3, 5, 10, 20, 35, 50],
    ),
    ..._series(
      id: 'location',
      title: 'İz Bırakan',
      description: (target) => '$target farklı konumda anı biriktir.',
      category: AchievementCategory.discovery,
      metric: AchievementMetric.uniqueLocations,
      targets: const [1, 3, 5, 10, 20, 35, 50],
    ),
    ..._series(
      id: 'geotag',
      title: 'Konum Ustası',
      description: (target) => '$target anıyı kesin GPS noktasıyla kaydet.',
      category: AchievementCategory.discovery,
      metric: AchievementMetric.geotaggedMemories,
      targets: const [1, 5, 10, 25, 50, 100],
    ),
    ..._series(
      id: 'region',
      title: 'Yedi Bölge',
      description: (target) =>
          'Türkiye’nin $target farklı bölgesinden en az bir il gez.',
      category: AchievementCategory.turkey,
      metric: AchievementMetric.turkeyRegions,
      targets: const [1, 2, 3, 4, 5, 7],
    ),
  ];

  static List<TravelAchievement> _series({
    required String id,
    required String title,
    required String Function(int) description,
    required AchievementCategory category,
    required AchievementMetric metric,
    required List<int> targets,
  }) => List.generate(targets.length, (index) {
    final target = targets[index];
    return TravelAchievement(
      id: '${id}_${index + 1}',
      title: '$title ${index + 1}',
      description: description(target),
      category: category,
      metric: metric,
      target: target,
    );
  });
}
