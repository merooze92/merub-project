import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:lifesync/services/travel_service.dart';

void main() {
  const service = TravelService();

  test('measures distance to route segments rather than destination', () {
    final route = [
      const LatLng(0, 0),
      const LatLng(0, 0.01),
    ];

    final near = service.distanceFromRouteMeters(
      const LatLng(0.0005, 0.005),
      route,
    );
    final far = service.distanceFromRouteMeters(
      const LatLng(0.005, 0.005),
      route,
    );

    expect(near, inInclusiveRange(50, 65));
    expect(far, greaterThan(500));
  });

  test('empty route cannot be treated as on-route', () {
    expect(
      service.distanceFromRouteMeters(const LatLng(0, 0), const []),
      double.infinity,
    );
  });
}
