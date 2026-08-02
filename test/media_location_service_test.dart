import 'package:flutter_test/flutter_test.dart';
import 'package:rota/services/media_location_service.dart';

void main() {
  test('EXIF derece dakika saniye değeri ondalık koordinata dönüşür', () {
    final latitude = MediaLocationService.dmsToDecimal(38, 25, 30);
    final longitude = MediaLocationService.dmsToDecimal(
      27,
      8,
      15,
      negative: true,
    );

    expect(latitude, closeTo(38.425, 0.000001));
    expect(longitude, closeTo(-27.1375, 0.000001));
  });

  test('otomatik Türkiye konumu ilçe ve il etiketi üretir', () {
    const location = AutomaticMediaLocation(
      latitude: 38.425,
      longitude: 27.1375,
      countryCode: 'TR',
      countryName: 'Türkiye',
      provincePlate: 35,
      provinceName: 'İzmir',
      districtName: 'Konak',
      addressResolved: true,
    );

    expect(location.isTurkey, isTrue);
    expect(location.label, 'Konak, İzmir');
  });

  test('adres çözülemese de gerçek GPS noktası kaybolmaz', () {
    const location = AutomaticMediaLocation(
      latitude: 48.8566,
      longitude: 2.3522,
      countryCode: 'WORLD',
      countryName: 'Bilinmeyen konum',
      regionName: 'GPS konumu',
      addressResolved: false,
    );

    expect(location.label, 'GPS konumu, Bilinmeyen konum');
    expect(location.latitude, 48.8566);
    expect(location.longitude, 2.3522);
  });
}
