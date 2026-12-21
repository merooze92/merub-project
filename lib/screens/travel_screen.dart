import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/life_sync_models.dart';
import '../services/location_capability.dart';
import '../services/travel_service.dart';
import '../services/weather_service.dart';
import '../state/app_controller.dart';
import '../theme/lifesync_theme.dart';
import '../utils/local_id.dart';
import '../widgets/auth_required_prompt.dart';
import '../widgets/life_sync_ui.dart';

class TravelScreen extends StatefulWidget {
  const TravelScreen({
    required this.controller,
    required this.authAccess,
    super.key,
  });

  final AppController controller;
  final AuthRequiredPrompt authAccess;

  @override
  State<TravelScreen> createState() => _TravelScreenState();
}

class _TravelScreenState extends State<TravelScreen> {
  final _destinationController = TextEditingController();
  final _travelService = const TravelService();
  final _weatherService = const WeatherService();

  Position? _position;
  TravelDestination? _destination;
  TravelRoute? _route;
  TravelTrip? _activeTrip;
  List<NearbyPlace> _nearbyPlaces = [];
  WeatherSnapshot? _destinationWeather;
  StreamSubscription<Position>? _positionSubscription;
  bool _loading = false;
  bool _deviationActive = false;
  int _deviationSamples = 0;
  String? _error;
  String? _nearbyError;
  String? _weatherError;

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _destinationController.dispose();
    super.dispose();
  }

  Future<void> _useCurrentLocation() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final position = await _weatherService.getCurrentPosition();
      if (!mounted) return;
      setState(() => _position = position);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _findRoute() async {
    final query = _destinationController.text.trim();
    if (query.isEmpty) {
      setState(() => _error = 'Enter a destination to find a route.');
      return;
    }
    if (_position == null) await _useCurrentLocation();
    if (!mounted || _position == null) return;

    setState(() {
      _loading = true;
      _error = null;
      _nearbyError = null;
      _weatherError = null;
      _destination = null;
      _route = null;
    });
    try {
      final destination = await _travelService.searchDestination(query);
      final route = await _travelService.getDrivingRoute(
        start: LatLng(_position!.latitude, _position!.longitude),
        destination: destination.point,
      );
      if (!mounted) return;
      setState(() {
        _destination = destination;
        _route = route;
      });

      unawaited(_loadDestinationDetails(destination));
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadDestinationDetails(TravelDestination destination) async {
    try {
      final places = await _travelService.getNearbyPlaces(
        center: destination.point,
      );
      if (mounted) setState(() => _nearbyPlaces = places);
    } catch (error) {
      if (mounted) setState(() => _nearbyError = '$error');
    }
    try {
      final weather = await _weatherService.getWeather(
        latitude: destination.point.latitude,
        longitude: destination.point.longitude,
      );
      if (mounted) setState(() => _destinationWeather = weather);
    } catch (error) {
      if (mounted) setState(() => _weatherError = '$error');
    }
  }

  Future<void> _startTrip() async {
    final position = _position;
    final destination = _destination;
    final route = _route;
    if (position == null || destination == null || route == null) return;

    final canSave = await widget.authAccess.requireAuthentication(
      context,
      feature: 'save trips',
    );
    if (!mounted || !canSave) return;

    final trip = TravelTrip(
      id: createLocalId(),
      start: TravelLocation(
        label: 'Current location',
        latitude: position.latitude,
        longitude: position.longitude,
      ),
      destination: TravelLocation(
        label: destination.name,
        latitude: destination.point.latitude,
        longitude: destination.point.longitude,
      ),
      startedAt: DateTime.now(),
      status: 'Active',
      distanceMeters: route.distanceMeters,
      estimatedDurationSeconds: route.durationSeconds,
    );

    try {
      await widget.controller.addTrip(trip);
      if (!mounted) return;
      setState(() {
        _activeTrip = trip;
        _deviationActive = false;
      });
      _positionSubscription = _weatherService.watchPosition().listen(
        _checkDeviation,
        onError: (Object error) {
          if (mounted) {
            setState(() => _error = 'Location tracking stopped: $error');
          }
        },
      );
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not start trip: $error');
    }
  }

  void _checkDeviation(Position position) {
    final route = _route;
    if (route == null) return;
    if (mounted) setState(() => _position = position);
    final distance = _travelService.distanceFromRouteMeters(
      LatLng(position.latitude, position.longitude),
      route.points,
    );
    final isOffRoute = distance > 150;
    _deviationSamples = isOffRoute ? _deviationSamples + 1 : 0;
    final confirmedDeviation = isOffRoute && _deviationSamples >= 2;
    if (!confirmedDeviation && !_deviationActive) return;
    if (!isOffRoute && !_deviationActive) return;
    if (confirmedDeviation == _deviationActive) return;
    _deviationActive = confirmedDeviation;
    if (!mounted) return;
    final notifications = InAppSnackbarNotificationCapability(
      ScaffoldMessenger.of(context),
    );
    unawaited(
      notifications.show(
        title: confirmedDeviation ? 'Route deviation' : 'Back on route',
        message: confirmedDeviation
            ? 'You are about ${distance.round()} m away from the selected route. Check your map.'
            : 'Your location is back near the selected route.',
      ),
    );
  }

  Future<void> _endTrip() async {
    final trip = _activeTrip;
    if (trip == null) return;
    final ended = TravelTrip(
      id: trip.id,
      start: trip.start,
      destination: trip.destination,
      startedAt: trip.startedAt,
      endedAt: DateTime.now(),
      status: 'Completed',
      distanceMeters: trip.distanceMeters,
      estimatedDurationSeconds: trip.estimatedDurationSeconds,
    );
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    try {
      await widget.controller.updateTrip(ended);
      if (mounted) setState(() => _activeTrip = null);
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not end trip: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Smart Travel')),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 920;
          final map = _buildMap(context, wide: wide);
          final details = _buildDetails(context);
          return SingleChildScrollView(
            padding: EdgeInsets.all(wide ? 26 : 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1320),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const PageHeading(
                      title: 'Travel, thoughtfully.',
                      subtitle:
                          'Plan a route, keep an eye on your journey, and know what to expect.',
                    ),
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 7, child: map),
                          const SizedBox(width: 20),
                          Expanded(flex: 4, child: details),
                        ],
                      )
                    else ...[
                      map,
                      const SizedBox(height: 16),
                      details,
                    ],
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMap(BuildContext context, {required bool wide}) {
    final position = _position;
    final destination = _destination;
    final route = _route;
    final mapHeight = wide ? 560.0 : 360.0;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: mapHeight,
        child: position == null
            ? _MapEmptyState(
                loading: _loading,
                error: _error,
                onLocate: _useCurrentLocation,
              )
            : Stack(
                children: [
                  FlutterMap(
                    key: ValueKey(route),
                    options: MapOptions(
                      initialCenter:
                          LatLng(position.latitude, position.longitude),
                      initialZoom: 12,
                      initialCameraFit: route == null
                          ? null
                          : CameraFit.bounds(
                              bounds: LatLngBounds.fromPoints(route.points),
                              padding: const EdgeInsets.all(48),
                            ),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.merub.lifesync',
                      ),
                      if (route != null)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: route.points,
                              strokeWidth: 6,
                              color: LifeSyncPalette.forest,
                            ),
                          ],
                        ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point:
                                LatLng(position.latitude, position.longitude),
                            width: 42,
                            height: 42,
                            child: const Icon(
                              Icons.my_location,
                              color: LifeSyncPalette.forest,
                              size: 28,
                            ),
                          ),
                          if (destination != null)
                            Marker(
                              point: destination.point,
                              width: 42,
                              height: 42,
                              child: const Icon(
                                Icons.location_on,
                                color: Color(0xFFB35447),
                                size: 36,
                              ),
                            ),
                          ..._nearbyPlaces.take(12).map(
                                (place) => Marker(
                                  point: place.point,
                                  width: 32,
                                  height: 32,
                                  child: Tooltip(
                                    message:
                                        '${place.name} · ${place.category}',
                                    child: const Icon(
                                      Icons.place,
                                      color: LifeSyncPalette.gold,
                                      size: 20,
                                    ),
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ],
                  ),
                  Positioned(
                    left: 14,
                    top: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.circle,
                              color: LifeSyncPalette.forest, size: 9),
                          const SizedBox(width: 7),
                          Text(
                            _activeTrip == null
                                ? 'Route preview'
                                : 'Trip in progress',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildDetails(BuildContext context) {
    final route = _route;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Where to?',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _loading ? null : _useCurrentLocation,
                  icon: const Icon(Icons.my_location),
                  label: Text(_position == null
                      ? 'Use my current location'
                      : 'Location ready'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _destinationController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _findRoute(),
                  decoration: const InputDecoration(
                    labelText: 'Destination',
                    hintText: 'Search for a place or address',
                    prefixIcon: Icon(Icons.place_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _loading ? null : _findRoute,
                  icon: _loading
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.alt_route),
                  label: Text(_loading ? 'Finding route...' : 'Find a route'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                ],
              ],
            ),
          ),
        ),
        if (route != null && _destination != null) ...[
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.navigation,
                          color: LifeSyncPalette.forest),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          _destination!.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _RouteMetric(
                        label: 'Distance',
                        value:
                            '${(route.distanceMeters / 1000).toStringAsFixed(1)} km',
                      ),
                      _RouteMetric(
                        label: 'Est. time',
                        value: '${(route.durationSeconds / 60).round()} min',
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (_activeTrip == null)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _startTrip,
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Start trip'),
                      ),
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _endTrip,
                        icon: const Icon(Icons.stop_circle_outlined),
                        label: const Text('End trip'),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    'Live tracking stays active only while this app is open.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          _destinationWeatherCard(context),
          const SizedBox(height: 14),
          _nearbyPlacesCard(context),
        ],
      ],
    );
  }

  Widget _destinationWeatherCard(BuildContext context) {
    final weather = _destinationWeather;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.cloud_outlined, color: LifeSyncPalette.gold),
            const SizedBox(width: 12),
            Expanded(
              child: weather == null
                  ? Text(
                      _weatherError ?? 'Loading destination weather…',
                      style: Theme.of(context).textTheme.bodyMedium,
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Destination weather  ·  ${weather.temperature.round()}°  ·  ${weather.condition}',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        const SizedBox(height: 3),
                        Text(weather.suggestion,
                            style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _nearbyPlacesCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nearby places',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (_nearbyError != null)
              Text(_nearbyError!, style: Theme.of(context).textTheme.bodySmall)
            else if (_nearbyPlaces.isEmpty)
              Text('Searching nearby cafes, fuel and essential services…',
                  style: Theme.of(context).textTheme.bodySmall)
            else
              ..._nearbyPlaces.take(4).map(
                    (place) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: const Icon(Icons.place_outlined,
                          color: LifeSyncPalette.gold),
                      title: Text(place.name),
                      subtitle: Text(place.category),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}

class _MapEmptyState extends StatelessWidget {
  const _MapEmptyState({
    required this.loading,
    required this.error,
    required this.onLocate,
  });

  final bool loading;
  final String? error;
  final VoidCallback onLocate;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.map_outlined,
                  size: 46, color: LifeSyncPalette.leaf),
              const SizedBox(height: 12),
              Text('Your map will appear here',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 5),
              Text(
                error ??
                    'Allow location access when you are ready to plan a trip.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              FilledButton.tonalIcon(
                onPressed: loading ? null : onLocate,
                icon: const Icon(Icons.my_location),
                label: Text(loading ? 'Finding location…' : 'Use my location'),
              ),
            ],
          ),
        ),
      );
}

class _RouteMetric extends StatelessWidget {
  const _RouteMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 3),
            Text(value, style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      );
}
