import 'package:exif/exif.dart';
import 'package:geocoding/geocoding.dart';
import 'package:image_picker/image_picker.dart';

import '../data/turkey_data.dart';
import '../models/travel_memory.dart';

class AutomaticMediaLocation {
  final double latitude;
  final double longitude;
  final String countryCode;
  final String countryName;
  final int? provincePlate;
  final String? provinceName;
  final String? districtName;
  final String? regionName;
  final bool addressResolved;

  const AutomaticMediaLocation({
    required this.latitude,
    required this.longitude,
    required this.countryCode,
    required this.countryName,
    this.provincePlate,
    this.provinceName,
    this.districtName,
    this.regionName,
    required this.addressResolved,
  });

  bool get isTurkey => countryCode.toUpperCase() == 'TR';

  String get label {
    final parts = isTurkey
        ? <String?>[districtName, provinceName]
        : <String?>[regionName, countryName];
    final label = parts
        .whereType<String>()
        .where((part) => part.trim().isNotEmpty && part != 'Genel')
        .toSet()
        .join(', ');
    return label.isEmpty ? 'GPS konumu' : label;
  }
}

class MediaLocationService {
  const MediaLocationService._();

  static Future<AutomaticMediaLocation?> detect(
    XFile file,
    TravelMediaType mediaType,
  ) async {
    if (mediaType == TravelMediaType.video) return null;

    try {
      final tags = await readExifFromBytes(
        await file.readAsBytes(),
        details: false,
        strict: false,
      );
      final coordinates = _coordinatesFromTags(tags);
      if (coordinates == null) return null;
      return _reverseGeocode(coordinates.$1, coordinates.$2);
    } catch (_) {
      return null;
    }
  }

  static Future<AutomaticMediaLocation> resolveCoordinates(
    double latitude,
    double longitude,
  ) {
    return _reverseGeocode(latitude, longitude);
  }

  static (double, double)? _coordinatesFromTags(Map<String, IfdTag> tags) {
    final latitudeTag = tags['GPS GPSLatitude'];
    final longitudeTag = tags['GPS GPSLongitude'];
    if (latitudeTag == null || longitudeTag == null) return null;

    final latitude = _decimalFromValues(latitudeTag.values.toList());
    final longitude = _decimalFromValues(longitudeTag.values.toList());
    if (latitude == null || longitude == null) return null;

    final latitudeRef = tags['GPS GPSLatitudeRef']?.printable
        .trim()
        .toUpperCase();
    final longitudeRef = tags['GPS GPSLongitudeRef']?.printable
        .trim()
        .toUpperCase();
    final signedLatitude = latitudeRef == 'S' ? -latitude : latitude;
    final signedLongitude = longitudeRef == 'W' ? -longitude : longitude;
    if (signedLatitude.abs() > 90 || signedLongitude.abs() > 180) return null;
    return (signedLatitude, signedLongitude);
  }

  static double? _decimalFromValues(List<dynamic> values) {
    if (values.length < 3) return null;
    final degrees = _asDouble(values[0]);
    final minutes = _asDouble(values[1]);
    final seconds = _asDouble(values[2]);
    if (degrees == null || minutes == null || seconds == null) return null;
    return dmsToDecimal(degrees, minutes, seconds);
  }

  static double? _asDouble(dynamic value) {
    if (value is Ratio) return value.toDouble();
    if (value is num) return value.toDouble();
    final text = value.toString().trim();
    if (text.contains('/')) {
      final parts = text.split('/');
      if (parts.length == 2) {
        final numerator = double.tryParse(parts[0]);
        final denominator = double.tryParse(parts[1]);
        if (numerator != null && denominator != null && denominator != 0) {
          return numerator / denominator;
        }
      }
    }
    return double.tryParse(text);
  }

  static double dmsToDecimal(
    double degrees,
    double minutes,
    double seconds, {
    bool negative = false,
  }) {
    final value = degrees + (minutes / 60) + (seconds / 3600);
    return negative ? -value : value;
  }

  static Future<AutomaticMediaLocation> _reverseGeocode(
    double latitude,
    double longitude,
  ) async {
    try {
      final placemarks = await Geocoding().placemarkFromCoordinates(
        latitude,
        longitude,
      );
      if (placemarks.isNotEmpty) {
        return _fromPlacemark(latitude, longitude, placemarks.first);
      }
    } catch (_) {
      // GPS koordinatı yine de korunur; adres daha sonra elle tamamlanabilir.
    }

    return AutomaticMediaLocation(
      latitude: latitude,
      longitude: longitude,
      countryCode: 'WORLD',
      countryName: 'Bilinmeyen konum',
      regionName: 'GPS konumu',
      addressResolved: false,
    );
  }

  static AutomaticMediaLocation _fromPlacemark(
    double latitude,
    double longitude,
    Placemark placemark,
  ) {
    final countryName = _value(placemark.country) ?? 'Bilinmeyen ülke';
    var countryCode = (_value(placemark.isoCountryCode) ?? '').toUpperCase();
    if (countryCode.isEmpty && _looksLikeTurkey(countryName)) {
      countryCode = 'TR';
    }
    if (countryCode.isEmpty) countryCode = 'WORLD';

    if (countryCode == 'TR') {
      final addressParts = <String?>[
        placemark.administrativeArea,
        placemark.subAdministrativeArea,
        placemark.locality,
        placemark.subLocality,
      ];
      final province = _findProvince(addressParts);
      final district = province == null
          ? _firstUseful(addressParts)
          : _findDistrict(province, addressParts);
      return AutomaticMediaLocation(
        latitude: latitude,
        longitude: longitude,
        countryCode: 'TR',
        countryName: 'Türkiye',
        provincePlate: province?.plateCode,
        provinceName: province?.name ?? _value(placemark.administrativeArea),
        districtName: district ?? 'Genel',
        addressResolved: province != null && district != null,
      );
    }

    final region =
        _value(placemark.administrativeArea) ??
        _value(placemark.subAdministrativeArea) ??
        _value(placemark.locality) ??
        'GPS konumu';
    return AutomaticMediaLocation(
      latitude: latitude,
      longitude: longitude,
      countryCode: countryCode,
      countryName: countryName,
      regionName: region,
      addressResolved: countryCode != 'WORLD',
    );
  }

  static Province? _findProvince(List<String?> candidates) {
    final normalizedCandidates = candidates
        .map(_normalize)
        .where((candidate) => candidate.isNotEmpty)
        .toList();
    for (final province in turkeyProvinces) {
      final provinceName = _normalize(province.name);
      if (normalizedCandidates.any(
        (candidate) =>
            candidate == provinceName ||
            candidate.startsWith('$provinceName ') ||
            candidate.endsWith(' $provinceName'),
      )) {
        return province;
      }
    }
    return null;
  }

  static String? _findDistrict(Province province, List<String?> candidates) {
    final normalizedCandidates = candidates
        .map(_normalize)
        .where((candidate) => candidate.isNotEmpty)
        .toList();
    for (final district in province.districts) {
      final districtName = _normalize(district);
      if (normalizedCandidates.any(
        (candidate) =>
            candidate == districtName ||
            candidate.startsWith('$districtName ') ||
            candidate.endsWith(' $districtName'),
      )) {
        return district;
      }
    }
    return null;
  }

  static String? _firstUseful(List<String?> values) {
    for (final value in values.reversed) {
      final clean = _value(value);
      if (clean != null) return clean;
    }
    return null;
  }

  static String? _value(String? value) {
    final clean = value?.trim();
    return clean == null || clean.isEmpty ? null : clean;
  }

  static bool _looksLikeTurkey(String value) {
    final normalized = _normalize(value);
    return normalized == 'turkiye' || normalized == 'turkey';
  }

  static String _normalize(String? value) {
    return (value ?? '')
        .trim()
        .toLowerCase()
        .replaceAll('ç', 'c')
        .replaceAll('ğ', 'g')
        .replaceAll('ı', 'i')
        .replaceAll('ö', 'o')
        .replaceAll('ş', 's')
        .replaceAll('ü', 'u')
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim();
  }
}
