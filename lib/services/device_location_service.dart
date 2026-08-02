import 'package:geolocator/geolocator.dart';

enum DeviceLocationFailure {
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  unavailable,
}

class DeviceLocationException implements Exception {
  final DeviceLocationFailure failure;

  const DeviceLocationException(this.failure);
}

class DevicePositionResult {
  final double latitude;
  final double longitude;
  final double accuracyMeters;

  const DevicePositionResult({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
  });
}

class DeviceLocationService {
  const DeviceLocationService._();

  static Future<DevicePositionResult> determine() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const DeviceLocationException(
          DeviceLocationFailure.serviceDisabled,
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        throw const DeviceLocationException(
          DeviceLocationFailure.permissionDeniedForever,
        );
      }
      if (permission == LocationPermission.denied) {
        throw const DeviceLocationException(
          DeviceLocationFailure.permissionDenied,
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return DevicePositionResult(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy,
      );
    } on DeviceLocationException {
      rethrow;
    } catch (_) {
      throw const DeviceLocationException(DeviceLocationFailure.unavailable);
    }
  }

  static Future<bool> openAppSettings() => Geolocator.openAppSettings();

  static Future<bool> openLocationSettings() =>
      Geolocator.openLocationSettings();
}
