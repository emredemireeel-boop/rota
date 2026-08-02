import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:video_thumbnail/video_thumbnail.dart';

import '../data/passport_data.dart';
import '../data/turkey_data.dart';
import '../models/memory_location.dart';
import '../models/travel_memory.dart';
import '../services/device_location_service.dart';
import '../services/location_resolver.dart';
import '../services/media_location_service.dart';
import '../services/media_storage.dart';
import '../services/memory_store.dart';

enum _LocationMode { photo, current, manual }

enum _LocationSettingsTarget { none, app, device }

class MediaComposerScreen extends StatefulWidget {
  final MemoryLocation? initialLocation;
  final Color accentColor;

  const MediaComposerScreen({
    super.key,
    this.initialLocation,
    this.accentColor = const Color(0xFF183D3D),
  });

  @override
  State<MediaComposerScreen> createState() => _MediaComposerScreenState();
}

class _MediaComposerScreenState extends State<MediaComposerScreen> {
  final _picker = ImagePicker();
  final _titleController = TextEditingController();
  final _noteController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  List<_PickedMedia> _pickedMedia = [];
  VideoPlayerController? _videoController;
  int _step = 0;
  bool _saving = false;
  int _savedMediaCount = 0;
  bool _analyzingLocations = false;
  int _analyzedLocationCount = 0;
  int _locationAnalysisRun = 0;
  _LocationMode _locationMode = _LocationMode.manual;
  bool _locationModeExplicitlyChosen = false;
  AutomaticMediaLocation? _currentDeviceLocation;
  double? _currentLocationAccuracy;
  bool _locatingDevice = false;
  String? _currentLocationError;
  _LocationSettingsTarget _locationSettingsTarget =
      _LocationSettingsTarget.none;
  String _countryCode = 'TR';
  int? _provincePlate;
  String? _district;
  String _mood = 'Mutlu';
  DateTime _date = DateTime.now();

  TravelMediaType get _primaryMediaType =>
      _pickedMedia.isEmpty ? TravelMediaType.image : _pickedMedia.first.type;

  int get _photoCount =>
      _pickedMedia.where((item) => item.type == TravelMediaType.image).length;

  int get _videoCount => _pickedMedia.length - _photoCount;

  int get _automaticLocationCount =>
      _pickedMedia.where((item) => item.automaticLocation != null).length;

  int get _missingLocationCount => _pickedMedia
      .where(
        (item) =>
            item.locationChecked &&
            (item.automaticLocation == null ||
                !item.automaticLocation!.addressResolved),
      )
      .length;

  bool get _photoModeRequiresManualLocation => _pickedMedia.any(
    (item) =>
        item.automaticLocation == null ||
        !item.automaticLocation!.addressResolved,
  );

  bool get _requiresManualLocation => switch (_locationMode) {
    _LocationMode.manual => true,
    _LocationMode.photo => _photoModeRequiresManualLocation,
    _LocationMode.current =>
      _currentDeviceLocation != null &&
          !_currentDeviceLocation!.addressResolved,
  };

  static const _moods = <(String, String)>[
    ('Mutlu', '😊'),
    ('Huzurlu', '🌿'),
    ('Heyecanlı', '✨'),
    ('Macera', '🧭'),
  ];

  @override
  void initState() {
    super.initState();
    final location = widget.initialLocation;
    if (location != null) {
      _locationMode = _LocationMode.manual;
      _locationModeExplicitlyChosen = true;
      _countryCode = location.scope == MemoryScope.turkey
          ? 'TR'
          : location.countryCode ?? 'TR';
      _provincePlate = location.provincePlate;
      if (location.districtName != null && location.districtName != 'Genel') {
        _district = location.districtName;
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  List<_CountryChoice> get _countries {
    final choices = <String, _CountryChoice>{
      'TR': const _CountryChoice('TR', 'Türkiye', '🇹🇷'),
    };
    for (final country in passportCountries) {
      choices.putIfAbsent(
        country.code,
        () => _CountryChoice(country.code, country.name, country.flag),
      );
    }
    final result = choices.values.toList();
    result.sort((a, b) {
      if (a.code == 'TR') return -1;
      if (b.code == 'TR') return 1;
      return a.name.compareTo(b.name);
    });
    return result;
  }

  _CountryChoice get _selectedCountry => _countries.firstWhere(
    (country) => country.code == _countryCode,
    orElse: () => const _CountryChoice('TR', 'Türkiye', '🇹🇷'),
  );

  Province? get _selectedProvince {
    if (_provincePlate == null) return null;
    final matches = turkeyProvinces.where(
      (province) => province.plateCode == _provincePlate,
    );
    return matches.isEmpty ? null : matches.first;
  }

  Future<void> _pickMedia(TravelMediaType type, ImageSource source) async {
    try {
      final XFile? file;
      if (type == TravelMediaType.video) {
        file = await _picker.pickVideo(
          source: source,
          maxDuration: const Duration(minutes: 3),
        );
      } else {
        file = await _picker.pickImage(
          source: source,
          requestFullMetadata: true,
        );
      }
      if (file == null || !mounted) return;
      await _setPickedMedia([_PickedMedia(file: file, type: type)]);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Medya açılamadı. Lütfen tekrar dene.')),
      );
    }
  }

  Future<void> _pickMultipleMedia({bool append = false}) async {
    try {
      final files = await _picker.pickMultipleMedia(
        requestFullMetadata: true,
        limit: 50,
      );
      if (files.isEmpty || !mounted) return;
      final picked = files
          .map((file) => _PickedMedia(file: file, type: _mediaTypeFor(file)))
          .toList();
      final combined = append ? [..._pickedMedia, ...picked] : picked;
      final unique = <String, _PickedMedia>{};
      for (final item in combined) {
        unique.putIfAbsent(item.file.path, () => item);
      }
      await _setPickedMedia(unique.values.take(50).toList());
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Toplu medya seçimi açılamadı. Lütfen tekrar dene.'),
        ),
      );
    }
  }

  TravelMediaType _mediaTypeFor(XFile file) {
    final mimeType = file.mimeType?.toLowerCase();
    if (mimeType?.startsWith('video/') == true) {
      return TravelMediaType.video;
    }
    final name = file.name.isNotEmpty ? file.name : file.path;
    final extension = name.contains('.')
        ? name.split('.').last.toLowerCase()
        : '';
    const videoExtensions = {'mp4', 'mov', 'm4v', 'avi', 'mkv', 'webm', '3gp'};
    return videoExtensions.contains(extension)
        ? TravelMediaType.video
        : TravelMediaType.image;
  }

  Future<void> _setPickedMedia(List<_PickedMedia> items) async {
    final analysisRun = ++_locationAnalysisRun;
    await _videoController?.dispose();
    _videoController = null;
    if (items.length == 1 && items.first.type == TravelMediaType.video) {
      final controller = VideoPlayerController.file(
        File(items.first.file.path),
      );
      await controller.initialize();
      _videoController = controller;
    }
    if (!mounted) return;
    setState(() {
      _pickedMedia = items;
      _analyzedLocationCount = items
          .where((item) => item.locationChecked)
          .length;
      _analyzingLocations = items.any((item) => !item.locationChecked);
    });
    if (_analyzingLocations) {
      await _analyzeMediaLocations(analysisRun);
    }
  }

  Future<void> _analyzeMediaLocations(int analysisRun) async {
    final pending = _pickedMedia
        .where((item) => !item.locationChecked)
        .toList(growable: false);
    for (final item in pending) {
      final location = await MediaLocationService.detect(item.file, item.type);
      if (!mounted || analysisRun != _locationAnalysisRun) return;
      final index = _pickedMedia.indexWhere(
        (current) => current.file.path == item.file.path,
      );
      if (index < 0) continue;
      setState(() {
        _pickedMedia = [..._pickedMedia]
          ..[index] = _pickedMedia[index].copyWith(
            automaticLocation: location,
            locationChecked: true,
          );
        _analyzedLocationCount = _pickedMedia
            .where((current) => current.locationChecked)
            .length;
      });
    }
    if (!mounted || analysisRun != _locationAnalysisRun) return;
    setState(() => _analyzingLocations = false);
  }

  Future<void> _removePickedMedia(int index) async {
    if (index < 0 || index >= _pickedMedia.length) return;
    final remaining = [..._pickedMedia]..removeAt(index);
    await _setPickedMedia(remaining);
  }

  void _prepareLocationStep() {
    if (!_locationModeExplicitlyChosen) {
      _locationMode = _automaticLocationCount > 0
          ? _LocationMode.photo
          : _LocationMode.manual;
    }
    _videoController?.pause();
    setState(() => _step = 1);
  }

  Future<void> _selectLocationMode(_LocationMode mode) async {
    if (mode == _LocationMode.photo && _automaticLocationCount == 0) return;
    setState(() {
      _locationMode = mode;
      _locationModeExplicitlyChosen = true;
    });
    if (mode == _LocationMode.current && _currentDeviceLocation == null) {
      await _useCurrentLocation();
    }
  }

  Future<void> _useCurrentLocation() async {
    if (_locatingDevice) return;
    setState(() {
      _locatingDevice = true;
      _currentLocationError = null;
      _locationSettingsTarget = _LocationSettingsTarget.none;
    });
    try {
      final position = await DeviceLocationService.determine();
      final location = await MediaLocationService.resolveCoordinates(
        position.latitude,
        position.longitude,
      );
      if (!mounted) return;
      setState(() {
        _currentDeviceLocation = location;
        _currentLocationAccuracy = position.accuracyMeters;
        _locatingDevice = false;
        if (location.addressResolved) {
          _countryCode = location.countryCode;
          _provincePlate = location.provincePlate;
          _district = location.districtName == 'Genel'
              ? null
              : location.districtName;
        }
      });
    } on DeviceLocationException catch (error) {
      if (!mounted) return;
      setState(() {
        _locatingDevice = false;
        switch (error.failure) {
          case DeviceLocationFailure.serviceDisabled:
            _currentLocationError =
                'Telefonun konum servisi kapalı. GPS’i açıp tekrar dene.';
            _locationSettingsTarget = _LocationSettingsTarget.device;
          case DeviceLocationFailure.permissionDenied:
            _currentLocationError =
                'Konum izni verilmedi. İzin vererek tekrar deneyebilirsin.';
          case DeviceLocationFailure.permissionDeniedForever:
            _currentLocationError =
                'Konum izni kalıcı olarak kapalı. Uygulama ayarlarından izin vermelisin.';
            _locationSettingsTarget = _LocationSettingsTarget.app;
          case DeviceLocationFailure.unavailable:
            _currentLocationError =
                'Kesin konum alınamadı. Açık bir alanda tekrar dene veya kendin seç.';
        }
      });
    }
  }

  Future<void> _openLocationSettings() async {
    switch (_locationSettingsTarget) {
      case _LocationSettingsTarget.app:
        await DeviceLocationService.openAppSettings();
      case _LocationSettingsTarget.device:
        await DeviceLocationService.openLocationSettings();
      case _LocationSettingsTarget.none:
        return;
    }
  }

  Future<void> _chooseCountry() async {
    final selected = await showSearch<_CountryChoice?>(
      context: context,
      delegate: _CountrySearchDelegate(_countries),
    );
    if (selected == null) return;
    setState(() {
      _countryCode = selected.code;
      if (_countryCode != 'TR') {
        _provincePlate = null;
        _district = null;
      }
    });
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      helpText: 'Anının tarihi',
      cancelText: 'Vazgeç',
      confirmText: 'Seç',
    );
    if (date != null) setState(() => _date = date);
  }

  Future<void> _save() async {
    if (_pickedMedia.isEmpty || _saving) return;
    if (!_formKey.currentState!.validate()) return;
    if (_locationMode == _LocationMode.current &&
        _currentDeviceLocation == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Önce “Mevcut konumumu bul” seçeneğine dokunmalısın.'),
        ),
      );
      return;
    }
    if (_requiresManualLocation &&
        _countryCode == 'TR' &&
        (_provincePlate == null || _district == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _locationMode == _LocationMode.manual
                ? 'Konumu kaydetmek için il ve ilçe seçmelisin.'
                : 'GPS noktasının adresini tamamlamak için il ve ilçe seçmelisin.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _saving = true;
      _savedMediaCount = 0;
    });
    final persistedPaths = <String>[];
    try {
      final country = _selectedCountry;
      final province = _selectedProvince;
      final needsFallbackCoordinates =
          _locationMode == _LocationMode.manual ||
          (_locationMode == _LocationMode.photo &&
              _photoModeRequiresManualLocation);
      final fallbackCoordinates = needsFallbackCoordinates
          ? await LocationResolver.resolve(
              countryName: country.name,
              provinceName: province?.name,
              districtName: _district,
            )
          : null;
      final now = DateTime.now();
      final capturedAt = DateTime(
        _date.year,
        _date.month,
        _date.day,
        now.hour,
        now.minute,
      );
      final memories = <TravelMemory>[];
      for (var index = 0; index < _pickedMedia.length; index++) {
        final item = _pickedMedia[index];
        final automaticLocation = switch (_locationMode) {
          _LocationMode.photo => item.automaticLocation,
          _LocationMode.current => _currentDeviceLocation,
          _LocationMode.manual => null,
        };
        final automaticAddressResolved =
            automaticLocation?.addressResolved == true;
        final countryCode = automaticAddressResolved
            ? automaticLocation!.countryCode
            : _countryCode;
        final isTurkey = countryCode == 'TR';
        final persistedPath = await MediaStorage.persist(item.file, item.type);
        persistedPaths.add(persistedPath);
        final defaultTitle = item.type == TravelMediaType.video
            ? 'Bir rota videosu'
            : 'Güzel bir an';
        final customTitle = _titleController.text.trim();
        final title = customTitle.isEmpty
            ? defaultTitle
            : _pickedMedia.length == 1
            ? customTitle
            : '$customTitle • ${index + 1}';
        memories.add(
          TravelMemory(
            id: '${now.microsecondsSinceEpoch + index}',
            scope: isTurkey ? MemoryScope.turkey : MemoryScope.world,
            title: title,
            note: _noteController.text.trim(),
            capturedAt: capturedAt.add(Duration(milliseconds: index)),
            mediaPath: persistedPath,
            mediaType: item.type,
            mood: _mood,
            latitude:
                automaticLocation?.latitude ?? fallbackCoordinates?.latitude,
            longitude:
                automaticLocation?.longitude ?? fallbackCoordinates?.longitude,
            provincePlate: automaticAddressResolved
                ? automaticLocation!.provincePlate
                : isTurkey
                ? province?.plateCode
                : null,
            provinceName: automaticAddressResolved
                ? automaticLocation!.provinceName
                : isTurkey
                ? province?.name
                : null,
            districtName: automaticAddressResolved
                ? automaticLocation!.districtName
                : isTurkey
                ? _district
                : null,
            countryCode: countryCode,
            countryName: automaticAddressResolved
                ? automaticLocation!.countryName
                : country.name,
            regionName: isTurkey
                ? null
                : automaticAddressResolved
                ? automaticLocation!.regionName
                : 'Genel',
          ),
        );
        if (mounted) setState(() => _savedMediaCount = index + 1);
      }
      await MemoryStore.instance.addAll(memories);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      await Future.wait(persistedPaths.map(MediaStorage.remove));
      if (!mounted) return;
      setState(() {
        _saving = false;
        _savedMediaCount = 0;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Medya grubu kaydedilemedi. Dosyalar korunuyor; tekrar deneyebilirsin.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F3EE),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F3EE),
        title: Text(
          _step == 0 ? 'Fotoğraf & Video' : 'Konumu ve anıyı tamamla',
        ),
        leading: IconButton(
          onPressed: () {
            if (_step == 1) {
              setState(() => _step = 0);
            } else {
              Navigator.pop(context, false);
            }
          },
          icon: const Icon(Icons.close_rounded),
        ),
      ),
      body: SafeArea(
        child: _step == 0 ? _buildMediaStep() : _buildLocationStep(),
      ),
    );
  }

  Widget _buildMediaStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Anılarını birlikte seç',
            style: GoogleFonts.outfit(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF183D3D),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Galerinden 50 medyaya kadar seç. Rota, fotoğraflardaki GPS bilgisini okuyup her anıyı gerçek noktasına yerleştirir.',
            style: GoogleFonts.inter(
              height: 1.45,
              color: const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 20),
          if (_pickedMedia.isEmpty)
            _MediaSourceGrid(
              accentColor: widget.accentColor,
              onSelected: _pickMedia,
              onMultipleSelected: _pickMultipleMedia,
            )
          else ...[
            _buildPickedPreview(),
            const SizedBox(height: 12),
            _buildLocationDetectionSummary(),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _setPickedMedia([]),
                    icon: const Icon(Icons.delete_sweep_outlined),
                    label: const Text('Temizle'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickMultipleMedia(append: true),
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: const Text('Daha ekle'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: widget.accentColor,
                ),
                onPressed: _analyzingLocations ? null : _prepareLocationStep,
                icon: _analyzingLocations
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(
                  _analyzingLocations
                      ? 'Konumlar okunuyor • $_analyzedLocationCount/${_pickedMedia.length}'
                      : _pickedMedia.length == 1
                      ? 'Bu medyayı kullan'
                      : '${_pickedMedia.length} medyayı birlikte kullan',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPickedPreview() {
    if (_pickedMedia.length > 1) {
      return _BulkMediaPreview(
        items: _pickedMedia,
        photoCount: _photoCount,
        videoCount: _videoCount,
        automaticLocationCount: _automaticLocationCount,
        onRemove: _removePickedMedia,
      );
    }
    final item = _pickedMedia.first;
    if (item.type == TravelMediaType.image) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Image.file(
          File(item.file.path),
          width: double.infinity,
          height: 390,
          fit: BoxFit.cover,
        ),
      );
    }
    final controller = _videoController!;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: AspectRatio(
        aspectRatio: controller.value.aspectRatio,
        child: Stack(
          alignment: Alignment.center,
          children: [
            VideoPlayer(controller),
            IconButton.filled(
              style: IconButton.styleFrom(
                backgroundColor: Colors.black.withValues(alpha: 0.55),
                foregroundColor: Colors.white,
                iconSize: 34,
              ),
              onPressed: () {
                setState(() {
                  controller.value.isPlaying
                      ? controller.pause()
                      : controller.play();
                });
              },
              icon: Icon(
                controller.value.isPlaying
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationDetectionSummary() {
    final isAnalyzing = _analyzingLocations;
    final hasAutomaticLocations = _automaticLocationCount > 0;
    final color = isAnalyzing
        ? const Color(0xFF365E9D)
        : hasAutomaticLocations
        ? const Color(0xFF276858)
        : const Color(0xFF9A5B32);
    final background = isAnalyzing
        ? const Color(0xFFEAF0FA)
        : hasAutomaticLocations
        ? const Color(0xFFE7F4EE)
        : const Color(0xFFFFF2E8);
    final icon = isAnalyzing
        ? Icons.manage_search_rounded
        : hasAutomaticLocations
        ? Icons.my_location_rounded
        : Icons.location_off_rounded;
    final title = isAnalyzing
        ? 'Fotoğrafların konumu okunuyor'
        : hasAutomaticLocations
        ? '$_automaticLocationCount medyanın GPS noktası bulundu'
        : 'Bu medyalarda kayıtlı GPS bilgisi yok';
    final detail = isAnalyzing
        ? '$_analyzedLocationCount/${_pickedMedia.length} medya incelendi'
        : _missingLocationCount > 0
        ? '$_missingLocationCount medya için sonraki adımda ortak adres seçebilirsin.'
        : 'İl, ilçe ve harita noktaları otomatik hazırlandı.';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: 21),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    height: 1.35,
                    color: const Color(0xFF596967),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAutomaticLocationsCard() {
    final locatedItems = _pickedMedia
        .where((item) => item.automaticLocation != null)
        .toList(growable: false);
    final visibleItems = locatedItems.take(4).toList(growable: false);
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFE7F4EE),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFBBDCCD)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.gps_fixed_rounded, color: Color(0xFF276858)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Otomatik bulunan konumlar',
                  style: GoogleFonts.outfit(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF183D3D),
                  ),
                ),
              ),
              Text(
                '${locatedItems.length}/${_pickedMedia.length}',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF276858),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          ...visibleItems.asMap().entries.map((entry) {
            final location = entry.value.automaticLocation!;
            return Padding(
              padding: EdgeInsets.only(top: entry.key == 0 ? 0 : 8),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${_pickedMedia.indexOf(entry.value) + 1}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF276858),
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          location.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF244B44),
                          ),
                        ),
                        Text(
                          '${location.latitude.toStringAsFixed(5)}, '
                          '${location.longitude.toStringAsFixed(5)}',
                          style: GoogleFonts.inter(
                            fontSize: 9,
                            color: const Color(0xFF647A73),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    location.addressResolved
                        ? Icons.check_circle_rounded
                        : Icons.gps_fixed_rounded,
                    size: 18,
                    color: const Color(0xFF2E7D6A),
                  ),
                ],
              ),
            );
          }),
          if (locatedItems.length > visibleItems.length) ...[
            const SizedBox(height: 9),
            Text(
              '+ ${locatedItems.length - visibleItems.length} otomatik konum daha',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF276858),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String get _locationHeaderText => switch (_locationMode) {
    _LocationMode.photo =>
      _photoModeRequiresManualLocation
          ? '$_automaticLocationCount GPS noktası hazır • '
                '$_missingLocationCount medya için adres seç'
          : 'Fotoğrafların kayıtlı GPS noktaları hazır',
    _LocationMode.current =>
      _currentDeviceLocation == null
          ? 'Mevcut konumunu bulup tüm medyalara uygula'
          : _currentDeviceLocation!.addressResolved
          ? 'Mevcut konum ve tam adres hazır'
          : 'GPS noktası hazır • adresi kendin tamamla',
    _LocationMode.manual => 'Harita konumunu ülke, il ve ilçeyle kendin seç',
  };

  String get _manualLocationHeading => switch (_locationMode) {
    _LocationMode.photo =>
      'Otomatik adresi tamamlanamayan $_missingLocationCount medya için ortak konum',
    _LocationMode.current =>
      'GPS noktası bulundu • il ve ilçe bilgisini kendin tamamla',
    _LocationMode.manual => 'Konumu kendin belirle',
  };

  String get _saveButtonText {
    final mediaLabel = _pickedMedia.length == 1
        ? 'Anıyı'
        : '${_pickedMedia.length} medyayı';
    return switch (_locationMode) {
      _LocationMode.photo => '$mediaLabel fotoğraf konumuyla kaydet',
      _LocationMode.current => '$mediaLabel mevcut konumla kaydet',
      _LocationMode.manual => '$mediaLabel seçtiğim konumla kaydet',
    };
  }

  Widget _buildLocationModeSelector() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFDCE5E1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Konum nasıl belirlensin?',
            style: GoogleFonts.outfit(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF183D3D),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'İstediğin yöntemi seçebilir, kaydetmeden önce değiştirebilirsin.',
            style: GoogleFonts.inter(
              fontSize: 11,
              height: 1.35,
              color: const Color(0xFF6C7B78),
            ),
          ),
          const SizedBox(height: 12),
          _LocationModeOption(
            icon: Icons.auto_awesome_rounded,
            title: 'Fotoğraftan otomatik al',
            subtitle: _automaticLocationCount == 0
                ? 'Seçilen medyada kayıtlı GPS bulunamadı'
                : '$_automaticLocationCount medyanın çekim noktası bulundu',
            selected: _locationMode == _LocationMode.photo,
            enabled: _automaticLocationCount > 0,
            onTap: () => _selectLocationMode(_LocationMode.photo),
          ),
          const SizedBox(height: 8),
          _LocationModeOption(
            icon: Icons.my_location_rounded,
            title: 'Mevcut konumumu kullan',
            subtitle: _currentDeviceLocation == null
                ? 'Telefonun GPS noktasını, ilini ve ilçesini bul'
                : '${_currentDeviceLocation!.label} • kesin nokta hazır',
            selected: _locationMode == _LocationMode.current,
            onTap: () => _selectLocationMode(_LocationMode.current),
          ),
          const SizedBox(height: 8),
          _LocationModeOption(
            icon: Icons.edit_location_alt_rounded,
            title: 'Kendim seçeyim',
            subtitle: 'Ülke, il ve ilçeyi elle belirle',
            selected: _locationMode == _LocationMode.manual,
            onTap: () => _selectLocationMode(_LocationMode.manual),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentLocationCard() {
    final location = _currentDeviceLocation;
    final success = location != null;
    final color = _locatingDevice
        ? const Color(0xFF365E9D)
        : success
        ? const Color(0xFF276858)
        : _currentLocationError != null
        ? const Color(0xFF9A5B32)
        : const Color(0xFF365E9D);
    final background = _locatingDevice
        ? const Color(0xFFEAF0FA)
        : success
        ? const Color(0xFFE7F4EE)
        : _currentLocationError != null
        ? const Color(0xFFFFF2E8)
        : const Color(0xFFEAF0FA);

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: _locatingDevice
                    ? const Padding(
                        padding: EdgeInsets.all(11),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        success
                            ? Icons.gps_fixed_rounded
                            : _currentLocationError != null
                            ? Icons.location_off_rounded
                            : Icons.my_location_rounded,
                        color: Colors.white,
                      ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _locatingDevice
                          ? 'Mevcut konumun bulunuyor'
                          : success
                          ? location.label
                          : _currentLocationError != null
                          ? 'Konum alınamadı'
                          : 'Mevcut konumunu haritaya ekle',
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _locatingDevice
                          ? 'GPS ve il/ilçe bilgileri kontrol ediliyor...'
                          : success
                          ? '${location.latitude.toStringAsFixed(6)}, '
                                '${location.longitude.toStringAsFixed(6)}'
                          : _currentLocationError ??
                                'Yalnızca bu anıyı kaydederken kullanılır.',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        height: 1.35,
                        color: const Color(0xFF596967),
                      ),
                    ),
                  ],
                ),
              ),
              if (success)
                IconButton(
                  tooltip: 'Konumu yenile',
                  onPressed: _locatingDevice ? null : _useCurrentLocation,
                  icon: const Icon(Icons.refresh_rounded),
                ),
            ],
          ),
          if (success && _currentLocationAccuracy != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.radar_rounded, size: 16, color: color),
                  const SizedBox(width: 6),
                  Text(
                    'Yaklaşık ${_currentLocationAccuracy!.round()} m doğruluk',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    location.addressResolved
                        ? 'İl ve ilçe hazır'
                        : 'Adres tamamlanmalı',
                    style: GoogleFonts.inter(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (!success && !_locatingDevice) ...[
            const SizedBox(height: 11),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: color),
                    onPressed: _useCurrentLocation,
                    icon: const Icon(Icons.gps_fixed_rounded),
                    label: Text(
                      _currentLocationError == null
                          ? 'Mevcut konumumu bul'
                          : 'Tekrar dene',
                    ),
                  ),
                ),
                if (_locationSettingsTarget !=
                    _LocationSettingsTarget.none) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _openLocationSettings,
                    child: const Text('Ayarlar'),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLocationStep() {
    final province = _selectedProvince;
    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF183D3D),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  Icon(
                    _pickedMedia.length > 1
                        ? Icons.collections_rounded
                        : _primaryMediaType == TravelMediaType.video
                        ? Icons.videocam_rounded
                        : Icons.photo_camera_rounded,
                    color: const Color(0xFFFFD166),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _locationHeaderText,
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _buildLocationModeSelector(),
            const SizedBox(height: 16),
            if (_locationMode == _LocationMode.photo &&
                _automaticLocationCount > 0) ...[
              _buildAutomaticLocationsCard(),
              const SizedBox(height: 16),
            ],
            if (_locationMode == _LocationMode.current) ...[
              _buildCurrentLocationCard(),
              const SizedBox(height: 16),
            ],
            if (_requiresManualLocation) ...[
              Text(
                _manualLocationHeading,
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF183D3D),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Ülke',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 7),
              InkWell(
                onTap: _chooseCountry,
                borderRadius: BorderRadius.circular(16),
                child: Ink(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 15,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFDDE3EA)),
                  ),
                  child: Row(
                    children: [
                      Text(
                        _selectedCountry.flag,
                        style: const TextStyle(fontSize: 24),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _selectedCountry.name,
                          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const Icon(Icons.search_rounded),
                    ],
                  ),
                ),
              ),
              if (_countryCode == 'TR') ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _provincePlate,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'İl *',
                    prefixIcon: Icon(Icons.location_city_rounded),
                  ),
                  items: turkeyProvinces
                      .map(
                        (item) => DropdownMenuItem(
                          value: item.plateCode,
                          child: Text('${item.plateCode} • ${item.name}'),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    setState(() {
                      _provincePlate = value;
                      _district = null;
                    });
                  },
                  validator: (value) => value == null ? 'İl seçmelisin' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: province?.districts.contains(_district) == true
                      ? _district
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'İlçe *',
                    prefixIcon: Icon(Icons.place_rounded),
                  ),
                  items: (province?.districts ?? const <String>[])
                      .map(
                        (district) => DropdownMenuItem(
                          value: district,
                          child: Text(district),
                        ),
                      )
                      .toList(),
                  onChanged: province == null
                      ? null
                      : (value) => setState(() => _district = value),
                  validator: (value) =>
                      value == null ? 'İlçe seçmelisin' : null,
                ),
              ] else ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F3F0),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        color: Color(0xFF2E7D6A),
                      ),
                      SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'Türkiye dışındaki ülkelerde il ve ilçe zorunlu değildir.',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
            const SizedBox(height: 16),
            TextFormField(
              controller: _titleController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Anının başlığı',
                hintText: 'Örn. Datça’da gün batımı',
                prefixIcon: Icon(Icons.title_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _noteController,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Kısa bir not',
                hintText: 'Bugünden aklında ne kalsın?',
                alignLabelWithHint: true,
                prefixIcon: Icon(Icons.edit_note_rounded),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _moods.map((item) {
                final selected = _mood == item.$1;
                return ChoiceChip(
                  label: Text('${item.$2} ${item.$1}'),
                  selected: selected,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _mood = item.$1),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            ListTile(
              tileColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: Icon(
                Icons.calendar_month_rounded,
                color: widget.accentColor,
              ),
              title: const Text('Anının tarihi'),
              trailing: Text(
                '${_date.day.toString().padLeft(2, '0')}.'
                '${_date.month.toString().padLeft(2, '0')}.${_date.year}',
                style: GoogleFonts.inter(fontWeight: FontWeight.w700),
              ),
              onTap: _pickDate,
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: widget.accentColor,
                ),
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.add_location_alt_rounded),
                label: Text(
                  _saving
                      ? '$_savedMediaCount/${_pickedMedia.length} haritaya ekleniyor...'
                      : _saveButtonText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickedMedia {
  final XFile file;
  final TravelMediaType type;
  final AutomaticMediaLocation? automaticLocation;
  final bool locationChecked;

  const _PickedMedia({
    required this.file,
    required this.type,
    this.automaticLocation,
    this.locationChecked = false,
  });

  _PickedMedia copyWith({
    AutomaticMediaLocation? automaticLocation,
    bool? locationChecked,
  }) {
    return _PickedMedia(
      file: file,
      type: type,
      automaticLocation: automaticLocation,
      locationChecked: locationChecked ?? this.locationChecked,
    );
  }
}

class _LocationModeOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _LocationModeOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = enabled
        ? selected
              ? const Color(0xFF183D3D)
              : const Color(0xFF506360)
        : const Color(0xFFA4AEAB);
    return Material(
      color: selected ? const Color(0xFFE4F1EC) : const Color(0xFFF7F8F6),
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: selected
                  ? const Color(0xFF74A894)
                  : const Color(0xFFE2E7E4),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 39,
                height: 39,
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFF276858)
                      : const Color(0xFFE8ECEA),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  icon,
                  size: 21,
                  color: selected ? Colors.white : foreground,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: foreground,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        height: 1.25,
                        color: enabled
                            ? const Color(0xFF71807D)
                            : const Color(0xFFA4AEAB),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : enabled
                    ? Icons.radio_button_unchecked_rounded
                    : Icons.block_rounded,
                size: 21,
                color: selected ? const Color(0xFF276858) : foreground,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BulkMediaPreview extends StatelessWidget {
  final List<_PickedMedia> items;
  final int photoCount;
  final int videoCount;
  final int automaticLocationCount;
  final ValueChanged<int> onRemove;

  const _BulkMediaPreview({
    required this.items,
    required this.photoCount,
    required this.videoCount,
    required this.automaticLocationCount,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFFDCE8E3)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF183D3D).withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF4F0),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.library_add_check_rounded,
                  color: Color(0xFF276858),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${items.length} medya seçildi',
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF183D3D),
                        ),
                      ),
                      Text(
                        '$photoCount fotoğraf • $videoCount video • '
                        '$automaticLocationCount GPS',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF647A73),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'EN FAZLA 50',
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.35,
                      color: Color(0xFF276858),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 0.82,
            ),
            itemBuilder: (context, index) => _PickedMediaTile(
              item: items[index],
              index: index,
              onRemove: () => onRemove(index),
            ),
          ),
        ],
      ),
    );
  }
}

class _PickedMediaTile extends StatefulWidget {
  final _PickedMedia item;
  final int index;
  final VoidCallback onRemove;

  const _PickedMediaTile({
    required this.item,
    required this.index,
    required this.onRemove,
  });

  @override
  State<_PickedMediaTile> createState() => _PickedMediaTileState();
}

class _PickedMediaTileState extends State<_PickedMediaTile> {
  Future<Uint8List?>? _thumbnail;

  @override
  void initState() {
    super.initState();
    _prepareThumbnail();
  }

  @override
  void didUpdateWidget(covariant _PickedMediaTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.file.path != widget.item.file.path) {
      _prepareThumbnail();
    }
  }

  void _prepareThumbnail() {
    _thumbnail = widget.item.type == TravelMediaType.video
        ? VideoThumbnail.thumbnailData(
            video: widget.item.file.path,
            imageFormat: ImageFormat.JPEG,
            maxWidth: 360,
            quality: 70,
          )
        : null;
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(
            color: const Color(0xFFE4ECE9),
            child: widget.item.type == TravelMediaType.image
                ? Image.file(File(widget.item.file.path), fit: BoxFit.cover)
                : FutureBuilder<Uint8List?>(
                    future: _thumbnail,
                    builder: (context, snapshot) {
                      final bytes = snapshot.data;
                      if (bytes != null) {
                        return Image.memory(bytes, fit: BoxFit.cover);
                      }
                      return const Center(
                        child: Icon(
                          Icons.videocam_rounded,
                          size: 34,
                          color: Color(0xFF54706A),
                        ),
                      );
                    },
                  ),
          ),
          Positioned(
            left: 6,
            bottom: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.62),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    widget.item.type == TravelMediaType.video
                        ? Icons.play_arrow_rounded
                        : Icons.photo_rounded,
                    size: 12,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '${widget.index + 1}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 5,
            bottom: 5,
            child: Container(
              width: 27,
              height: 27,
              decoration: BoxDecoration(
                color: widget.item.locationChecked
                    ? widget.item.automaticLocation == null
                          ? const Color(0xFF9A5B32)
                          : const Color(0xFF276858)
                    : const Color(0xFF365E9D),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: widget.item.locationChecked
                  ? Icon(
                      widget.item.automaticLocation == null
                          ? Icons.location_off_rounded
                          : Icons.my_location_rounded,
                      size: 14,
                      color: Colors.white,
                    )
                  : const Padding(
                      padding: EdgeInsets.all(7),
                      child: CircularProgressIndicator(
                        strokeWidth: 1.8,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
          Positioned(
            right: 5,
            top: 5,
            child: Material(
              color: Colors.black.withValues(alpha: 0.62),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: widget.onRemove,
                child: const SizedBox(
                  width: 29,
                  height: 29,
                  child: Icon(
                    Icons.close_rounded,
                    size: 17,
                    color: Colors.white,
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

class _MediaSourceGrid extends StatelessWidget {
  final Color accentColor;
  final Future<void> Function(TravelMediaType, ImageSource) onSelected;
  final Future<void> Function({bool append}) onMultipleSelected;

  const _MediaSourceGrid({
    required this.accentColor,
    required this.onSelected,
    required this.onMultipleSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _BulkSourceCard(
          accentColor: accentColor,
          onTap: () => onMultipleSelected(),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: Divider(color: Colors.blueGrey.shade100)),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'TEK MEDYA',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: Color(0xFF82908D),
                ),
              ),
            ),
            Expanded(child: Divider(color: Colors.blueGrey.shade100)),
          ],
        ),
        const SizedBox(height: 14),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.96,
          children: [
            _SourceCard(
              icon: Icons.camera_alt_rounded,
              title: 'Fotoğraf çek',
              subtitle: 'Kamerayı aç',
              color: accentColor,
              onTap: () =>
                  onSelected(TravelMediaType.image, ImageSource.camera),
            ),
            _SourceCard(
              icon: Icons.photo_library_rounded,
              title: 'Fotoğraf seç',
              subtitle: 'Galeriden tek ekle',
              color: const Color(0xFFB56D40),
              onTap: () =>
                  onSelected(TravelMediaType.image, ImageSource.gallery),
            ),
            _SourceCard(
              icon: Icons.videocam_rounded,
              title: 'Video çek',
              subtitle: '3 dakikaya kadar',
              color: const Color(0xFF365E9D),
              onTap: () =>
                  onSelected(TravelMediaType.video, ImageSource.camera),
            ),
            _SourceCard(
              icon: Icons.video_library_rounded,
              title: 'Video seç',
              subtitle: 'Galeriden tek ekle',
              color: const Color(0xFF7A4D8B),
              onTap: () =>
                  onSelected(TravelMediaType.video, ImageSource.gallery),
            ),
          ],
        ),
      ],
    );
  }
}

class _BulkSourceCard extends StatelessWidget {
  final Color accentColor;
  final VoidCallback onTap;

  const _BulkSourceCard({required this.accentColor, required this.onTap});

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
            gradient: LinearGradient(
              colors: [accentColor, const Color(0xFF276858)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: accentColor.withValues(alpha: 0.22),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.22),
                  ),
                ),
                child: const Icon(
                  Icons.collections_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Toplu medya seç',
                          style: GoogleFonts.outfit(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFD166),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'YENİ',
                            style: TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF4F3A00),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Fotoğraf + video • Tek seferde 50 dosya',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_rounded,
                color: Colors.white,
                size: 25,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _SourceCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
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
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: color.withValues(alpha: 0.24)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(17),
                ),
                child: Icon(icon, size: 29, color: color),
              ),
              const Spacer(),
              Text(
                title,
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF203332),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: const Color(0xFF7A8584),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountryChoice {
  final String code;
  final String name;
  final String flag;

  const _CountryChoice(this.code, this.name, this.flag);
}

class _CountrySearchDelegate extends SearchDelegate<_CountryChoice?> {
  final List<_CountryChoice> countries;

  _CountrySearchDelegate(this.countries);

  @override
  String get searchFieldLabel => 'Ülke ara';

  List<_CountryChoice> get _filtered {
    final normalized = query.toLowerCase().trim();
    if (normalized.isEmpty) return countries;
    return countries
        .where(
          (country) =>
              country.name.toLowerCase().contains(normalized) ||
              country.code.toLowerCase() == normalized,
        )
        .toList();
  }

  @override
  List<Widget> buildActions(BuildContext context) => [
    if (query.isNotEmpty)
      IconButton(
        onPressed: () => query = '',
        icon: const Icon(Icons.close_rounded),
      ),
  ];

  @override
  Widget buildLeading(BuildContext context) => IconButton(
    onPressed: () => close(context, null),
    icon: const Icon(Icons.arrow_back_rounded),
  );

  @override
  Widget buildResults(BuildContext context) => _buildList();

  @override
  Widget buildSuggestions(BuildContext context) => _buildList();

  Widget _buildList() {
    return ListView.builder(
      itemCount: _filtered.length,
      itemBuilder: (context, index) {
        final country = _filtered[index];
        return ListTile(
          leading: Text(country.flag, style: const TextStyle(fontSize: 25)),
          title: Text(country.name),
          trailing: Text(country.code),
          onTap: () => close(context, country),
        );
      },
    );
  }
}
