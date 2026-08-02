import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/travel_memory.dart';
import '../services/gallery_download_service.dart';
import '../services/memory_store.dart';
import '../theme/rota_theme.dart';
import '../widgets/memory_media.dart';

class MemoryDetailScreen extends StatefulWidget {
  final List<TravelMemory> memories;
  final int initialIndex;

  const MemoryDetailScreen({
    super.key,
    required this.memories,
    this.initialIndex = 0,
  });

  @override
  State<MemoryDetailScreen> createState() => _MemoryDetailScreenState();
}

class _MemoryDetailScreenState extends State<MemoryDetailScreen> {
  late final PageController _pageController;
  late final List<String> _memoryIds;
  late final Map<String, TravelMemory> _initialMemoriesById;
  late int _currentIndex;
  bool _downloading = false;
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _initialMemoriesById = {
      for (final memory in widget.memories) memory.id: memory,
    };
    _memoryIds = widget.memories.map((memory) => memory.id).toSet().toList();
    _currentIndex = widget.initialIndex.clamp(
      0,
      (_memoryIds.length - 1).clamp(0, _memoryIds.length),
    );
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  List<TravelMemory> _resolvedMemories() {
    final allMemories = MemoryStore.instance.memories;
    final resolved = <TravelMemory>[];
    for (final id in _memoryIds) {
      TravelMemory? matchedMemory;
      for (final memory in allMemories) {
        if (memory.id == id) {
          matchedMemory = memory;
          break;
        }
      }
      final memory = matchedMemory ?? _initialMemoriesById[id];
      if (memory != null) resolved.add(memory);
    }
    return resolved;
  }

  Future<void> _download(TravelMemory memory) async {
    if (_downloading) return;
    setState(() => _downloading = true);
    try {
      await GalleryDownloadService.save(memory);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Medya “Rota” albümüne kaydedildi.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Galeri izni verilemedi veya medya bulunamadı.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _share(BuildContext actionContext, TravelMemory memory) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final files = <XFile>[];
      List<String>? fileNameOverrides;
      if (memory.mediaPath.isNotEmpty && File(memory.mediaPath).existsSync()) {
        files.add(XFile(memory.mediaPath));
      } else if (!memory.isVideo && memory.imageBase64.isNotEmpty) {
        files.add(XFile.fromData(memory.imageBytes, mimeType: 'image/jpeg'));
        fileNameOverrides = ['rota_${memory.id}.jpg'];
      }

      final note = memory.note.trim();
      final text = [
        memory.title,
        memory.locationLabel,
        _longDate(memory.capturedAt),
        if (note.isNotEmpty) note,
        'Rota Dünya ile paylaşıldı.',
      ].join('\n');
      final box = actionContext.findRenderObject() as RenderBox?;
      final origin = box == null
          ? null
          : box.localToGlobal(Offset.zero) & box.size;
      await SharePlus.instance.share(
        ShareParams(
          title: memory.title,
          subject: 'Rota Dünya • ${memory.locationLabel}',
          text: text,
          files: files.isEmpty ? null : files,
          fileNameOverrides: fileNameOverrides,
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Paylaşım menüsü açılamadı.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _openMap(TravelMemory memory) async {
    if (!memory.hasCoordinates) return;
    final coordinates = '${memory.latitude},${memory.longitude}';
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': coordinates,
    });
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      await launchUrl(uri);
    }
  }

  Future<void> _copyLocation(TravelMemory memory) async {
    final coordinates = memory.hasCoordinates
        ? '${memory.latitude!.toStringAsFixed(6)}, '
              '${memory.longitude!.toStringAsFixed(6)}'
        : 'Koordinat bilgisi yok';
    await Clipboard.setData(
      ClipboardData(text: '${memory.locationLabel}\n$coordinates'),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Konum bilgisi panoya kopyalandı.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _edit(TravelMemory memory) async {
    final edits = await showModalBottomSheet<_MemoryEdits>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MemoryEditSheet(memory: memory),
    );
    if (edits == null) return;
    await MemoryStore.instance.updateDetails(
      id: memory.id,
      title: edits.title,
      note: edits.note,
      mood: edits.mood,
      capturedAt: edits.capturedAt,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Anı ayrıntıları güncellendi.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _delete(TravelMemory memory) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(
          Icons.delete_forever_rounded,
          color: RotaColors.terracotta,
          size: 34,
        ),
        title: const Text('Bu anı kalıcı olarak silinsin mi?'),
        content: Text(
          '“${memory.title}” ve medya dosyası Rota arşivinden kaldırılacak. '
          'Bu işlem geri alınamaz.',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: RotaColors.terracotta,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Kalıcı sil'),
          ),
        ],
      ),
    );
    if (approved != true) return;

    final removedIndex = _memoryIds.indexOf(memory.id);
    _memoryIds.remove(memory.id);
    await MemoryStore.instance.delete(memory.id);
    if (!mounted) return;
    if (_memoryIds.isEmpty) {
      Navigator.pop(context, true);
      return;
    }

    setState(() {
      _currentIndex = removedIndex.clamp(0, _memoryIds.length - 1);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pageController.hasClients) {
        _pageController.jumpToPage(_currentIndex);
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Anı ve medya dosyası silindi.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: MemoryStore.instance,
      builder: (context, _) {
        final memories = _resolvedMemories();
        if (memories.isEmpty) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final safeIndex = _currentIndex.clamp(0, memories.length - 1);
        final memory = memories[safeIndex];
        return Scaffold(
          backgroundColor: RotaColors.paper,
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _buildMediaHero(memories, safeIndex)),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 38),
                sliver: SliverList.list(
                  children: [
                    _buildHeading(memory),
                    const SizedBox(height: 16),
                    _buildActions(memory),
                    if (memory.note.trim().isNotEmpty) ...[
                      const SizedBox(height: 18),
                      _SectionCard(
                        icon: Icons.format_quote_rounded,
                        title: 'Bu anının hikâyesi',
                        child: Text(
                          memory.note.trim(),
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            height: 1.55,
                            color: const Color(0xFF53615F),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    _buildLocationCard(memory),
                    const SizedBox(height: 14),
                    _buildMetadataCard(memory),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: RotaColors.terracotta,
                        side: BorderSide(
                          color: RotaColors.terracotta.withValues(alpha: 0.45),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      onPressed: () => _delete(memory),
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('Bu anıyı kalıcı olarak sil'),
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

  Widget _buildMediaHero(List<TravelMemory> memories, int safeIndex) {
    final height = MediaQuery.sizeOf(context).height.clamp(650, 950) * 0.54;
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: memories.length,
            onPageChanged: (index) => setState(() => _currentIndex = index),
            itemBuilder: (context, index) {
              final memory = memories[index];
              return GestureDetector(
                onTap: () => showMemoryMediaViewer(context, memory),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: const Color(0xFF102826),
                      child: MemoryMediaThumbnail(memory: memory),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x99000000),
                            Color(0x00000000),
                            Color(0x66000000),
                          ],
                          stops: [0, 0.44, 1],
                        ),
                      ),
                    ),
                    Center(
                      child: Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.78),
                          ),
                        ),
                        child: Icon(
                          memory.isVideo
                              ? Icons.play_arrow_rounded
                              : Icons.zoom_out_map_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          Positioned(
            left: 12,
            right: 12,
            top: 0,
            child: SafeArea(
              bottom: false,
              child: Row(
                children: [
                  _HeroButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Geri',
                    onTap: () => Navigator.pop(context),
                  ),
                  const Spacer(),
                  if (memories.length > 1)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${safeIndex + 1} / ${memories.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  const SizedBox(width: 8),
                  _HeroButton(
                    icon: memories[safeIndex].isFavorite
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    iconColor: memories[safeIndex].isFavorite
                        ? RotaColors.gold
                        : Colors.white,
                    tooltip: 'Favori',
                    onTap: () => MemoryStore.instance.toggleFavorite(
                      memories[safeIndex].id,
                    ),
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<String>(
                    tooltip: 'Anı seçenekleri',
                    color: Colors.white,
                    onSelected: (value) {
                      if (value == 'edit') _edit(memories[safeIndex]);
                      if (value == 'delete') _delete(memories[safeIndex]);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'edit',
                        child: _MenuRow(
                          icon: Icons.edit_rounded,
                          label: 'Ayrıntıları düzenle',
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: _MenuRow(
                          icon: Icons.delete_outline_rounded,
                          label: 'Anıyı sil',
                          destructive: true,
                        ),
                      ),
                    ],
                    child: const _HeroButtonVisual(
                      icon: Icons.more_horiz_rounded,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 18,
            right: 18,
            bottom: 15,
            child: Row(
              children: [
                _GlassChip(
                  icon: memories[safeIndex].isVideo
                      ? Icons.videocam_rounded
                      : Icons.photo_camera_rounded,
                  label: memories[safeIndex].isVideo ? 'Video' : 'Fotoğraf',
                ),
                const SizedBox(width: 8),
                _GlassChip(
                  icon: Icons.sentiment_satisfied_alt_rounded,
                  label: memories[safeIndex].mood,
                ),
                const Spacer(),
                if (memories.length > 1)
                  Row(
                    children: List.generate(
                      memories.length.clamp(0, 8),
                      (index) => AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: index == safeIndex ? 17 : 6,
                        height: 6,
                        margin: const EdgeInsets.only(left: 4),
                        decoration: BoxDecoration(
                          color: index == safeIndex
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeading(TravelMemory memory) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.location_on_rounded,
              size: 18,
              color: RotaColors.terracotta,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                memory.locationLabel.isEmpty
                    ? 'Konum bilgisi yok'
                    : memory.locationLabel,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: RotaColors.terracotta,
                ),
              ),
            ),
            Text(
              _shortDate(memory.capturedAt),
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF7A8584),
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Text(
          memory.title,
          style: GoogleFonts.outfit(
            fontSize: 29,
            height: 1.05,
            fontWeight: FontWeight.w800,
            color: RotaColors.ink,
          ),
        ),
      ],
    );
  }

  Widget _buildActions(TravelMemory memory) {
    return Row(
      children: [
        Expanded(
          child: _DetailAction(
            icon: _downloading
                ? Icons.hourglass_top_rounded
                : Icons.download_rounded,
            label: 'Kaydet',
            onTap: _downloading ? null : () => _download(memory),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Builder(
            builder: (actionContext) => _DetailAction(
              icon: _sharing
                  ? Icons.hourglass_top_rounded
                  : Icons.share_rounded,
              label: 'Paylaş',
              onTap: _sharing ? null : () => _share(actionContext, memory),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _DetailAction(
            icon: Icons.edit_rounded,
            label: 'Düzenle',
            onTap: () => _edit(memory),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _DetailAction(
            icon: Icons.map_rounded,
            label: 'Harita',
            onTap: memory.hasCoordinates ? () => _openMap(memory) : null,
          ),
        ),
      ],
    );
  }

  Widget _buildLocationCard(TravelMemory memory) {
    final coordinates = memory.hasCoordinates
        ? '${memory.latitude!.toStringAsFixed(6)}, '
              '${memory.longitude!.toStringAsFixed(6)}'
        : 'Kesin koordinat kaydedilmemiş';
    return _SectionCard(
      icon: Icons.explore_rounded,
      title: 'Konum ayrıntıları',
      trailing: IconButton(
        tooltip: 'Konumu kopyala',
        onPressed: () => _copyLocation(memory),
        icon: const Icon(Icons.copy_rounded, size: 19),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            memory.locationLabel.isEmpty
                ? memory.countryName ?? 'Konum bilgisi yok'
                : memory.locationLabel,
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: RotaColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            coordinates,
            style: GoogleFonts.inter(
              fontSize: 11,
              color: const Color(0xFF71807D),
            ),
          ),
          if (memory.hasCoordinates) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFE5F1EC),
                  foregroundColor: RotaColors.ink,
                  elevation: 0,
                ),
                onPressed: () => _openMap(memory),
                icon: const Icon(Icons.directions_rounded),
                label: const Text('Yol tarifi ve haritada aç'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetadataCard(TravelMemory memory) {
    return _SectionCard(
      icon: Icons.info_outline_rounded,
      title: 'Medya bilgileri',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _InfoPill(
            icon: Icons.calendar_month_rounded,
            label: _longDate(memory.capturedAt),
          ),
          _InfoPill(
            icon: memory.isVideo ? Icons.movie_rounded : Icons.image_rounded,
            label: memory.isVideo ? 'Video' : 'Fotoğraf',
          ),
          _InfoPill(
            icon: Icons.sentiment_satisfied_alt_rounded,
            label: memory.mood,
          ),
          _InfoPill(icon: Icons.sd_storage_rounded, label: _fileSize(memory)),
          _InfoPill(
            icon: memory.isFavorite
                ? Icons.star_rounded
                : Icons.star_border_rounded,
            label: memory.isFavorite ? 'Favori anı' : 'Normal anı',
          ),
        ],
      ),
    );
  }
}

class _MemoryEditSheet extends StatefulWidget {
  final TravelMemory memory;

  const _MemoryEditSheet({required this.memory});

  @override
  State<_MemoryEditSheet> createState() => _MemoryEditSheetState();
}

class _MemoryEditSheetState extends State<_MemoryEditSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _noteController;
  late String _mood;
  late DateTime _capturedAt;

  static const _moods = ['Mutlu', 'Huzurlu', 'Heyecanlı', 'Macera'];

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.memory.title);
    _noteController = TextEditingController(text: widget.memory.note);
    _mood = widget.memory.mood;
    _capturedAt = widget.memory.capturedAt;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _capturedAt,
      firstDate: DateTime(1990),
      lastDate: DateTime.now(),
      helpText: 'Anının tarihini seç',
      cancelText: 'Vazgeç',
      confirmText: 'Seç',
    );
    if (date == null) return;
    setState(() {
      _capturedAt = DateTime(
        date.year,
        date.month,
        date.day,
        _capturedAt.hour,
        _capturedAt.minute,
      );
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _MemoryEdits(
        title: _titleController.text.trim(),
        note: _noteController.text.trim(),
        mood: _mood,
        capturedAt: _capturedAt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        18,
        12,
        18,
        18 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: RotaColors.paper,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCAD2D0),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Anıyı düzenle',
                style: GoogleFonts.outfit(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: RotaColors.ink,
                ),
              ),
              const SizedBox(height: 15),
              TextFormField(
                controller: _titleController,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Başlık',
                  prefixIcon: Icon(Icons.title_rounded),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Başlık boş bırakılamaz'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                minLines: 3,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Anı notu',
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.edit_note_rounded),
                ),
              ),
              const SizedBox(height: 13),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: _moods.map((mood) {
                  return ChoiceChip(
                    label: Text(mood),
                    selected: _mood == mood,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _mood = mood),
                  );
                }).toList(),
              ),
              const SizedBox(height: 13),
              ListTile(
                tileColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                leading: const Icon(Icons.calendar_month_rounded),
                title: const Text('Anının tarihi'),
                trailing: Text(
                  _shortDate(_capturedAt),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                onTap: _pickDate,
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.save_rounded),
                  label: const Text('Değişiklikleri kaydet'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MemoryEdits {
  final String title;
  final String note;
  final String mood;
  final DateTime capturedAt;

  const _MemoryEdits({
    required this.title,
    required this.note,
    required this.mood,
    required this.capturedAt,
  });
}

class _DetailAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _DetailAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: enabled ? Colors.white : const Color(0xFFE7E9E7),
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Icon(
                icon,
                size: 22,
                color: enabled ? RotaColors.ink : const Color(0xFF9BA3A1),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: enabled ? RotaColors.ink : const Color(0xFF9BA3A1),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;

  const _SectionCard({
    required this.icon,
    required this.title,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: RotaColors.ink.withValues(alpha: 0.055),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F1ED),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 19, color: RotaColors.ink),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: RotaColors.ink,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _HeroButton extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String tooltip;
  final VoidCallback onTap;

  const _HeroButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: _HeroButtonVisual(icon: icon, iconColor: iconColor),
      ),
    );
  }
}

class _HeroButtonVisual extends StatelessWidget {
  final IconData icon;
  final Color iconColor;

  const _HeroButtonVisual({required this.icon, this.iconColor = Colors.white});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Icon(icon, color: iconColor, size: 22),
    );
  }
}

class _GlassChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _GlassChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.46),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F4F2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: const Color(0xFF527068)),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF527068),
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool destructive;

  const _MenuRow({
    required this.icon,
    required this.label,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = destructive ? RotaColors.terracotta : RotaColors.ink;
    return Row(
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: color),
          ),
        ),
      ],
    );
  }
}

String _shortDate(DateTime date) {
  return '${date.day.toString().padLeft(2, '0')}.'
      '${date.month.toString().padLeft(2, '0')}.${date.year}';
}

String _longDate(DateTime date) {
  const months = [
    'Ocak',
    'Şubat',
    'Mart',
    'Nisan',
    'Mayıs',
    'Haziran',
    'Temmuz',
    'Ağustos',
    'Eylül',
    'Ekim',
    'Kasım',
    'Aralık',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

String _fileSize(TravelMemory memory) {
  if (memory.mediaPath.isNotEmpty) {
    final file = File(memory.mediaPath);
    if (file.existsSync()) return _formatBytes(file.lengthSync());
  }
  if (memory.imageBase64.isNotEmpty) {
    return _formatBytes(memory.imageBytes.length);
  }
  return 'Dosya yok';
}

String _formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kilobytes = bytes / 1024;
  if (kilobytes < 1024) return '${kilobytes.toStringAsFixed(1)} KB';
  final megabytes = kilobytes / 1024;
  return '${megabytes.toStringAsFixed(1)} MB';
}
