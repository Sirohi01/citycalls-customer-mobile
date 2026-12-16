import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../models/realtime_models.dart';
import '../providers/realtime_providers.dart';
import '../theme/app_theme.dart';

// CARTO Voyager tiles (OpenStreetMap data): the public
// tile.openstreetmap.org server throttles app traffic, which left the map
// blank. Override per build with --dart-define=MAP_TILE_URL=...
const _tileUrl = String.fromEnvironment(
  'MAP_TILE_URL',
  defaultValue:
      'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
);
const _attribution = String.fromEnvironment(
  'MAP_TILE_ATTRIBUTION',
  defaultValue: '© OpenStreetMap · © CARTO',
);

/// Live technician tracking on the booking screen (technician.location-
/// updated over the socket). The camera follows the technician, and the
/// header shows how far away they are and a rough arrival time.
class LiveMapSection extends ConsumerStatefulWidget {
  final String requestId;
  const LiveMapSection({super.key, required this.requestId});

  @override
  ConsumerState<LiveMapSection> createState() => _LiveMapSectionState();
}

class _LiveMapSectionState extends ConsumerState<LiveMapSection> {
  // Kept separately: the same stream also carries status/assignment events,
  // and those must not make the map forget the last position.
  ServiceRequestRealtimeEvent? _lastLocation;
  final _controller = MapController();
  bool _mapReady = false;
  bool _following = true;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    // Re-renders "updated 2 min ago" without waiting for a new ping.
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  void _follow(LatLng point) {
    if (!_mapReady || !_following) return;
    try {
      _controller.move(point, math.max(_controller.camera.zoom, 15));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(serviceRequestRealtimeProvider(widget.requestId), (previous, next) {
      final event = next.valueOrNull;
      if (event != null &&
          event.type == RealtimeEventType.locationUpdated &&
          event.lat != null &&
          event.lng != null) {
        setState(() => _lastLocation = event);
        _follow(LatLng(event.lat!, event.lng!));
      }
    });

    final loc = _lastLocation;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.neutral200)),
      child: loc == null ? _emptyState() : _map(loc),
    );
  }

  Widget _emptyState() {
    return Container(
      height: 150,
      color: AppColors.neutral100,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.route_outlined, color: AppColors.neutral500, size: 28),
          SizedBox(height: 8),
          Text(
            'You can track your technician here once they start travelling to you.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.neutral500, fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  Widget _map(ServiceRequestRealtimeEvent loc) {
    final point = LatLng(loc.lat!, loc.lng!);
    final meters = loc.distanceMeters;
    final age = loc.at == null ? null : DateTime.now().difference(loc.at!);
    final stale = age != null && age > const Duration(minutes: 3);

    return SizedBox(
      height: 230,
      child: Stack(
        fit: StackFit.expand,
        children: [
          FlutterMap(
            mapController: _controller,
            options: MapOptions(
              initialCenter: point,
              initialZoom: 15,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onMapReady: () => _mapReady = true,
              onPositionChanged: (_, hasGesture) {
                if (hasGesture && _following) setState(() => _following = false);
              },
            ),
            children: [
              TileLayer(
                urlTemplate: _tileUrl,
                subdomains: const ['a', 'b', 'c', 'd'],
                retinaMode: RetinaMode.isHighDensity(context),
                userAgentPackageName: 'com.citycalls.customer',
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: point,
                    width: 46,
                    height: 46,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.black,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: [
                          BoxShadow(
                              color: Colors.black.withValues(alpha: 0.3),
                              blurRadius: 8),
                        ],
                      ),
                      child: const Icon(Icons.two_wheeler_rounded,
                          color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ],
          ),
          Positioned(
            left: 12,
            top: 12,
            right: 12,
            child: Row(
              children: [
                Flexible(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.black,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      meters == null
                          ? 'Technician on the way'
                          : meters <= 150
                              ? 'Technician has almost reached'
                              : '${_distance(meters)} away · ${_eta(meters)}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (age != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      stale ? 'Last seen ${_ago(age)}' : 'Live',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: stale ? AppColors.neutral500 : const Color(0xFF16A34A),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (!_following)
            Positioned(
              right: 12,
              bottom: 12,
              child: Material(
                color: Colors.white,
                shape: const CircleBorder(),
                elevation: 3,
                child: IconButton(
                  tooltip: 'Follow technician',
                  onPressed: () {
                    setState(() => _following = true);
                    _follow(point);
                  },
                  icon: const Icon(Icons.my_location_rounded, size: 20),
                ),
              ),
            ),
          const Positioned(
            left: 8,
            bottom: 6,
            child: Text(_attribution,
                style: TextStyle(fontSize: 9, color: Colors.black54)),
          ),
        ],
      ),
    );
  }

  static String _distance(int m) => m < 1000
      ? '${(m / 10).round() * 10} m'
      : '${(m / 1000).toStringAsFixed(m < 10000 ? 1 : 0)} km';

  // Straight-line distance × ~1.35 road factor at ~20 km/h city traffic.
  static String _eta(int m) {
    final minutes = math.max(1, (m * 1.35 / 1000 / 20 * 60).round());
    return minutes < 60 ? 'about $minutes min' : 'about ${(minutes / 60).toStringAsFixed(1)} h';
  }

  static String _ago(Duration d) =>
      d.inMinutes < 60 ? '${d.inMinutes} min ago' : '${d.inHours} h ago';
}
