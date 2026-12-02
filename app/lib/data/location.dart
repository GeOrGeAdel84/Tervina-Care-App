import 'package:geolocator/geolocator.dart';

/// Why a location could not be captured, in both languages (shown to the user as is).
class LocationException implements Exception {
  final String ar, en;
  LocationException(this.ar, this.en);
  String text(bool isAr) => isAr ? ar : en;
  @override
  String toString() => en;
}

/// Asks for permission if needed and returns the current position (works on phone and in the browser).
Future<({double lat, double lng})> captureLocation() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw LocationException('خدمة الموقع (GPS) مقفولة. شغّلها وحاول تاني.', 'Location service is off. Turn it on and try again.');
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied) {
      throw LocationException('لازم تسمح للتطبيق بالوصول للموقع عشان نسجّله.', 'Please allow location access so we can save it.');
    }
    if (perm == LocationPermission.deniedForever) {
      throw LocationException('صلاحية الموقع مرفوضة. افتحها من إعدادات المتصفح أو الموبايل ثم حاول تاني.',
          'Location permission is blocked. Enable it in the browser or phone settings, then try again.');
    }
    final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)));
    return (lat: p.latitude, lng: p.longitude);
  } on LocationException {
    rethrow;
  } catch (_) {
    throw LocationException('تعذر تحديد موقعك. اتأكد من الـ GPS والإنترنت وحاول تاني.',
        'Could not get your location. Check GPS and internet, then try again.');
  }
}
