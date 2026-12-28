import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
class LocationService {
  Future<Position> getCurrentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) throw Exception('Turn on device location (GPS).');
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.deniedForever) throw Exception('Allow location in device Settings.');
    if (permission == LocationPermission.denied) throw Exception('Location permission was denied.');
    return await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 25)));
  }
  Future<String> getAddressFromLatLng(double lat, double lng) async {
    try {
      final places = await placemarkFromCoordinates(lat,lng).timeout(const Duration(seconds: 5));
      if (places.isNotEmpty) {
        final p = places.first;
        return [p.street,p.subLocality,p.locality].where((v)=> v != null && v.trim().isNotEmpty).join(', ');
      }
    } catch (_) {}
    return '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}';
  }
  static Map<String,dynamic> body(Position p) => {'latitude':p.latitude,'longitude':p.longitude,'accuracy':p.accuracy};
}
