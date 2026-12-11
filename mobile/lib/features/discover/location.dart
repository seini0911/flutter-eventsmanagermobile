import 'package:geolocator/geolocator.dart';

import '../../api/events_api.dart';

/// Why there is no position.
enum LocationIssue { serviceOff, denied, deniedForever, unavailable }

class LocationResult {
  const LocationResult.found(GeoPoint this.point) : issue = null;
  const LocationResult.failed(LocationIssue this.issue) : point = null;

  final GeoPoint? point;
  final LocationIssue? issue;
}

/// Where the user is, roughly. Asks for permission the first time.
abstract interface class LocationSource {
  Future<LocationResult> current();

  /// Opens the system settings when permission was refused for good.
  Future<void> openSettings();
}

/// The device's position through geolocator: low accuracy (a few hundred
/// metres) is enough for "near me", and comes faster and cheaper.
class DeviceLocation implements LocationSource {
  const DeviceLocation();

  @override
  Future<LocationResult> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return const LocationResult.failed(LocationIssue.serviceOff);
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      switch (permission) {
        case LocationPermission.denied:
          return const LocationResult.failed(LocationIssue.denied);
        case LocationPermission.deniedForever:
          return const LocationResult.failed(LocationIssue.deniedForever);
        case LocationPermission.whileInUse || LocationPermission.always || LocationPermission.unableToDetermine:
          break;
      }
      Position? last;
      try {
        last = await Geolocator.getLastKnownPosition(); // not offered on the web
      } on Object {
        last = null;
      }
      final p =
          last ??
          await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 10)),
          );
      return LocationResult.found((lat: p.latitude, lng: p.longitude));
    } on Object {
      return const LocationResult.failed(LocationIssue.unavailable);
    }
  }

  @override
  Future<void> openSettings() async {
    await Geolocator.openAppSettings();
  }
}
