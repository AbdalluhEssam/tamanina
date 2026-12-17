import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanina/core/services/location_service.dart';

class _Geocoder extends GeocodingPlatform {
  var online = false;
  var lookups = 0;

  @override
  Future<void> setLocaleIdentifier(String localeIdentifier) async {}

  @override
  Future<List<Placemark>> placemarkFromCoordinates(
    double latitude,
    double longitude,
  ) async {
    lookups++;
    if (!online) throw Exception('offline');
    return const [Placemark(locality: 'بنها', isoCountryCode: 'EG')];
  }
}

void main() {
  test('a position found offline gets its city name once online', () async {
    SharedPreferences.setMockInitialValues({
      'location_cached_lat': 30.46,
      'location_cached_lng': 31.18,
      'location_cached_timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    final geocoder = _Geocoder();
    GeocodingPlatform.instance = geocoder;
    final service = LocationService();
    await service.initialize();

    final offline = await service.getCurrentLocation();
    expect(offline.latitude, 30.46);
    expect(offline.cityName, isNull);

    geocoder.online = true;
    final online = await service.getCurrentLocation();
    expect(online.cityName, 'بنها');
    expect(service.getLastKnownLocation()?.cityName, 'بنها');
    expect(service.getLastKnownLocation()?.countryName, 'EG');

    // A known name is not looked up again.
    final lookups = geocoder.lookups;
    await service.getCurrentLocation();
    expect(geocoder.lookups, lookups);
  });
}
