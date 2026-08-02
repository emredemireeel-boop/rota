import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/travel_memory.dart';
import '../services/gallery_download_service.dart';
import '../services/memory_store.dart';
import '../widgets/memory_media.dart';
import 'memory_detail_screen.dart';

enum _GalleryFilter { all, photos, videos, favorites }

class LocationGalleryScreen extends StatefulWidget {
  final String? locationKey;
  final Set<String>? memoryIds;
  final String? title;
  final MemoryScope? scope;

  const LocationGalleryScreen({
    super.key,
    this.locationKey,
    this.memoryIds,
    this.title,
    this.scope,
  });

  @override
  State<LocationGalleryScreen> createState() => _LocationGalleryScreenState();
}

class _LocationGalleryScreenState extends State<LocationGalleryScreen> {
  bool _downloading = false;
  bool _newestFirst = true;
  _GalleryFilter _filter = _GalleryFilter.all;

  List<TravelMemory> _sourceMemories(MemoryStore store) {
    final memories = widget.memoryIds != null
        ? store.memories
              .where((memory) => widget.memoryIds!.contains(memory.id))
              .toList()
        : widget.locationKey == null
        ? store.memories
        : store.forLocation(widget.locationKey!);
    return widget.scope == null
        ? memories
        : memories.where((memory) => memory.scope == widget.scope).toList();
  }

  List<TravelMemory> _memories(MemoryStore store) {
    final scoped = _sourceMemories(store);
    final filtered = switch (_filter) {
      _GalleryFilter.photos => scoped.where((memory) => !memory.isVideo),
      _GalleryFilter.videos => scoped.where((memory) => memory.isVideo),
      _GalleryFilter.favorites => scoped.where((memory) => memory.isFavorite),
      _GalleryFilter.all => scoped,
    };
    final result = filtered.toList();
    result.sort(
      (a, b) => _newestFirst
          ? b.capturedAt.compareTo(a.capturedAt)
          : a.capturedAt.compareTo(b.capturedAt),
    );
    return result;
  }

  Future<void> _downloadOne(TravelMemory memory) async {
    try {
      await GalleryDownloadService.save(memory);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Medya cihaz galerisine kaydedildi.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Galeriye kaydetmek için izin verilmesi gerekiyor.'),
        ),
      );
    }
  }

  Future<void> _downloadAll(List<TravelMemory> memories) async {
    if (memories.isEmpty || _downloading) return;
    setState(() => _downloading = true);
    try {
      final count = await GalleryDownloadService.saveAll(memories);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$count medya “Rota” albümüne indirildi.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bazı medyalar indirilemedi. Galeri iznini kontrol et.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F1EA),
      appBar: AppBar(
        backgroundColor: const Color(0xFF183D3D),
        foregroundColor: Colors.white,
        title: Text(widget.title ?? 'Genel Galeri'),
        actions: [
          IconButton(
            tooltip: _newestFirst
                ? 'Eskiden yeniye sırala'
                : 'Yeniden eskiye sırala',
            onPressed: () => setState(() => _newestFirst = !_newestFirst),
            icon: Icon(
              _newestFirst
                  ? Icons.arrow_downward_rounded
                  : Icons.arrow_upward_rounded,
            ),
          ),
          AnimatedBuilder(
            animation: MemoryStore.instance,
            builder: (context, _) {
              final memories = _memories(MemoryStore.instance);
              return IconButton(
                tooltip: 'Galerinin tamamını indir',
                onPressed: _downloading || memories.isEmpty
                    ? null
                    : () => _downloadAll(memories),
                icon: _downloading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.download_for_offline_rounded),
              );
            },
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: MemoryStore.instance,
        builder: (context, _) {
          final sourceMemories = _sourceMemories(MemoryStore.instance);
          final memories = _memories(MemoryStore.instance);
          if (sourceMemories.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Bu konumda henüz fotoğraf veya video yok.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
                color: const Color(0xFF183D3D),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '${memories.length} medya • Ayrıntılar için bir karta dokun',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: Colors.white.withValues(alpha: 0.72),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _GalleryFilterChip(
                            label: 'Tümü',
                            icon: Icons.grid_view_rounded,
                            selected: _filter == _GalleryFilter.all,
                            onTap: () =>
                                setState(() => _filter = _GalleryFilter.all),
                          ),
                          _GalleryFilterChip(
                            label: 'Fotoğraflar',
                            icon: Icons.photo_rounded,
                            selected: _filter == _GalleryFilter.photos,
                            onTap: () =>
                                setState(() => _filter = _GalleryFilter.photos),
                          ),
                          _GalleryFilterChip(
                            label: 'Videolar',
                            icon: Icons.videocam_rounded,
                            selected: _filter == _GalleryFilter.videos,
                            onTap: () =>
                                setState(() => _filter = _GalleryFilter.videos),
                          ),
                          _GalleryFilterChip(
                            label: 'Favoriler',
                            icon: Icons.star_rounded,
                            selected: _filter == _GalleryFilter.favorites,
                            onTap: () => setState(
                              () => _filter = _GalleryFilter.favorites,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: memories.isEmpty
                    ? _FilteredGalleryEmpty(
                        onReset: () =>
                            setState(() => _filter = _GalleryFilter.all),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.all(12),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 10,
                              childAspectRatio: 0.78,
                            ),
                        itemCount: memories.length,
                        itemBuilder: (context, index) {
                          final memory = memories[index];
                          return _GalleryCard(
                            memory: memory,
                            onOpen: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => MemoryDetailScreen(
                                  memories: memories,
                                  initialIndex: index,
                                ),
                              ),
                            ),
                            onDownload: () => _downloadOne(memory),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FilteredGalleryEmpty extends StatelessWidget {
  final VoidCallback onReset;

  const _FilteredGalleryEmpty({required this.onReset});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.filter_alt_off_rounded,
              size: 42,
              color: Color(0xFF82908D),
            ),
            const SizedBox(height: 10),
            Text(
              'Bu filtrede medya yok',
              style: GoogleFonts.outfit(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF183D3D),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: onReset,
              icon: const Icon(Icons.grid_view_rounded),
              label: const Text('Tüm medyayı göster'),
            ),
          ],
        ),
      ),
    );
  }
}

class _GalleryFilterChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _GalleryFilterChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: Material(
        color: selected ? Colors.white : Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: selected ? const Color(0xFF183D3D) : Colors.white,
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: selected ? const Color(0xFF183D3D) : Colors.white,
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

class _GalleryCard extends StatelessWidget {
  final TravelMemory memory;
  final VoidCallback onOpen;
  final VoidCallback onDownload;

  const _GalleryCard({
    required this.memory,
    required this.onOpen,
    required this.onDownload,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MemoryMediaThumbnail(memory: memory),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black.withValues(alpha: 0.52),
                        foregroundColor: Colors.white,
                        visualDensity: VisualDensity.compact,
                      ),
                      tooltip: 'Cihaz galerisine indir',
                      onPressed: onDownload,
                      icon: const Icon(Icons.download_rounded, size: 19),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.52),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        memory.isVideo
                            ? Icons.videocam_rounded
                            : Icons.photo_camera_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    memory.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF243432),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    memory.locationLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: const Color(0xFF7A8584),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
