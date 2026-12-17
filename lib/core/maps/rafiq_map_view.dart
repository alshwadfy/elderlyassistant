import 'dart:async';
import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:latlong2/latlong.dart' as ll;

import '../config/app_config.dart';
import '../services/location_service.dart';
import '../theme/rafiq_colors.dart';
import '../widgets/safe_tap.dart';

enum RafiqMarkerKind { elder, home, hospital, caregiver, sos }

class RafiqMapMarker extends Equatable {
  const RafiqMapMarker({
    required this.id,
    GeoPoint? position,
    GeoPoint? point,
    required this.title,
    String? snippet,
    String? subtitle,
    RafiqMarkerKind? kind,
    this.color,
    this.isHome = false,
    this.isElder = false,
    this.onTap,
  }) : position = position ?? point ?? GeoPoint.heliopolisHome,
       snippet = snippet ?? subtitle,
       kind =
           kind ??
           (isElder
               ? RafiqMarkerKind.elder
               : (isHome ? RafiqMarkerKind.home : RafiqMarkerKind.hospital));

  final String id;
  final GeoPoint position;
  final String title;
  final String? snippet;
  final RafiqMarkerKind kind;
  final Color? color;
  final bool isHome;
  final bool isElder;
  final VoidCallback? onTap;

  LatLng get latLng => LatLng(position.latitude, position.longitude);

  double get hue => switch (kind) {
    RafiqMarkerKind.home => BitmapDescriptor.hueAzure,
    RafiqMarkerKind.elder => BitmapDescriptor.hueBlue,
    RafiqMarkerKind.hospital => BitmapDescriptor.hueViolet,
    RafiqMarkerKind.caregiver => BitmapDescriptor.hueGreen,
    RafiqMarkerKind.sos => BitmapDescriptor.hueRose,
  };

  @override
  List<Object?> get props => [id, position, title, snippet, kind, color];
}

class RafiqMapRoute extends Equatable {
  const RafiqMapRoute({
    required this.id,
    required this.points,
    this.color = const Color(0xFF2563EB),
    this.width = 6,
  });

  final String id;
  final List<GeoPoint> points;
  final Color color;
  final num width;

  @override
  List<Object?> get props => [id, points, color, width];
}

class RafiqMapZone extends Equatable {
  const RafiqMapZone({
    required this.id,
    required this.center,
    required this.radiusMeters,
    this.fillColor = const Color(0x2E3B82F6),
    this.strokeColor = const Color(0xFF2563EB),
  });

  final String id;
  final GeoPoint center;
  final double radiusMeters;
  final Color fillColor;
  final Color strokeColor;

  @override
  List<Object?> get props => [id, center, radiusMeters, fillColor, strokeColor];
}

/// Google Maps surface for Rafiq (رفيق) (`WayHome`, `Hospitals`, `SafeLocation`, `SOS`).
///
/// - Builds strongly typed `google_maps_flutter` `Set<Marker>`, `Set<Polyline>`,
///   and `Set<Circle>` + Night mode JSON map styling.
/// - Automatically mounts native `GoogleMap` on Android/iOS when
///   `GOOGLE_MAPS_API_KEY` is supplied, and renders an interactive coordinate-accurate
///   map canvas when running in `flutter test`, desktop preview, or before the
///   production API key is injected (preventing iOS `GMSServices` missing-key crashes).
class RafiqMapView extends StatefulWidget {
  const RafiqMapView({
    super.key,
    required this.center,
    this.zoom = 15.5,
    this.height = 220,
    this.markers = const [],
    this.routes = const [],
    this.zones = const [],
    this.topStartBadge,
    this.topEndOverlay,
    this.bottomStartBadge,
    VoidCallback? onMapTap,
    VoidCallback? onTapMap,
    this.onTapLatLng,
    this.showMyLocationDot = false,
    this.showRecenterButton = true,
    this.forceNativeGoogleMap = false,
  }) : onMapTap = onMapTap ?? onTapMap;

  final GeoPoint center;
  final double zoom;
  final double height;
  final List<RafiqMapMarker> markers;
  final List<RafiqMapRoute> routes;
  final List<RafiqMapZone> zones;
  final Widget? topStartBadge;
  final Widget? topEndOverlay;
  final Widget? bottomStartBadge;
  final VoidCallback? onMapTap;
  final ValueChanged<GeoPoint>? onTapLatLng;
  final bool showMyLocationDot;
  final bool showRecenterButton;
  final bool forceNativeGoogleMap;

  static const String nightMapStyleJson = '''
[
  {"elementType":"geometry","stylers":[{"color":"#14223d"}]},
  {"elementType":"labels.text.fill","stylers":[{"color":"#b0c4de"}]},
  {"elementType":"labels.text.stroke","stylers":[{"color":"#0e1730"}]},
  {"featureType":"road","elementType":"geometry","stylers":[{"color":"#283b5e"}]},
  {"featureType":"poi.park","elementType":"geometry","stylers":[{"color":"#17382e"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#0b1528"}]}
]
''';

  Set<Marker> buildGoogleMarkers() {
    return markers
        .map(
          (m) => Marker(
            markerId: MarkerId(m.id),
            position: m.latLng,
            icon: BitmapDescriptor.defaultMarkerWithHue(m.hue),
            infoWindow: InfoWindow(title: m.title, snippet: m.snippet),
            onTap: m.onTap,
          ),
        )
        .toSet();
  }

  Set<Polyline> buildGooglePolylines() {
    return routes
        .where((r) => r.points.length >= 2)
        .map(
          (r) => Polyline(
            polylineId: PolylineId(r.id),
            points: r.points
                .map((p) => LatLng(p.latitude, p.longitude))
                .toList(growable: false),
            color: r.color,
            width: r.width.round(),
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
            jointType: JointType.round,
          ),
        )
        .toSet();
  }

  Set<Circle> buildGoogleCircles() {
    return zones
        .map(
          (z) => Circle(
            circleId: CircleId(z.id),
            center: LatLng(z.center.latitude, z.center.longitude),
            radius: z.radiusMeters,
            fillColor: z.fillColor,
            strokeColor: z.strokeColor,
            strokeWidth: 2,
          ),
        )
        .toSet();
  }

  List<fm.Marker> buildOsmMarkers() {
    return markers
        .map(
          (m) => fm.Marker(
            point: ll.LatLng(m.position.latitude, m.position.longitude),
            width: 48,
            height: 48,
            child: _PinBadge(marker: m),
          ),
        )
        .toList(growable: false);
  }

  List<fm.Polyline> buildOsmPolylines() {
    return routes
        .where((r) => r.points.length >= 2)
        .map(
          (r) => fm.Polyline(
            points: r.points
                .map((p) => ll.LatLng(p.latitude, p.longitude))
                .toList(growable: false),
            color: r.color,
            strokeWidth: r.width.toDouble(),
          ),
        )
        .toList(growable: false);
  }

  List<fm.CircleMarker> buildOsmCircles() {
    return zones
        .map(
          (z) => fm.CircleMarker(
            point: ll.LatLng(z.center.latitude, z.center.longitude),
            radius: z.radiusMeters,
            useRadiusInMeter: true,
            color: z.fillColor,
            borderColor: z.strokeColor,
            borderStrokeWidth: 2,
          ),
        )
        .toList(growable: false);
  }

  @override
  State<RafiqMapView> createState() => _RafiqMapViewState();
}

class _RafiqMapViewState extends State<RafiqMapView> {
  GoogleMapController? _googleController;
  final fm.MapController _osmController = fm.MapController();
  final TransformationController _previewTransform = TransformationController();

  bool get _isFlutterTestEnvironment {
    final bindingType = WidgetsBinding.instance.runtimeType.toString();
    return bindingType.contains('TestWidgetsFlutterBinding') ||
        bindingType.contains('AutomatedTestWidgetsFlutterBinding');
  }

  bool get _useNativeGoogleMap {
    if (widget.forceNativeGoogleMap) return true;
    if (_isFlutterTestEnvironment || kIsWeb) return false;
    final isMobile =
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    return isMobile && AppConfig.isGoogleMapsConfigured;
  }

  bool get _useOpenStreetMap =>
      !_isFlutterTestEnvironment && !_useNativeGoogleMap;

  @override
  void didUpdateWidget(covariant RafiqMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.center != widget.center) {
      if (_googleController != null) {
        unawaited(
          _googleController!.animateCamera(
            CameraUpdate.newLatLngZoom(
              LatLng(widget.center.latitude, widget.center.longitude),
              widget.zoom,
            ),
          ),
        );
      } else if (_useOpenStreetMap) {
        try {
          _osmController.move(
            ll.LatLng(widget.center.latitude, widget.center.longitude),
            widget.zoom,
          );
        } catch (_) {
          // Map controller may not be attached yet on first frame.
        }
      }
    }
  }

  @override
  void dispose() {
    _googleController?.dispose();
    _osmController.dispose();
    _previewTransform.dispose();
    super.dispose();
  }

  void _recenter() {
    if (_googleController != null) {
      unawaited(
        _googleController!.animateCamera(
          CameraUpdate.newLatLngZoom(
            LatLng(widget.center.latitude, widget.center.longitude),
            widget.zoom,
          ),
        ),
      );
    } else if (_useOpenStreetMap) {
      try {
        _osmController.move(
          ll.LatLng(widget.center.latitude, widget.center.longitude),
          widget.zoom,
        );
      } catch (_) {}
    } else {
      _previewTransform.value = Matrix4.identity();
    }
  }

  fm.Marker _buildBlueLocationDotMarker(GeoPoint point) {
    return fm.Marker(
      point: ll.LatLng(point.latitude, point.longitude),
      width: 24,
      height: 24,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF2563EB),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2563EB).withValues(alpha: 0.45),
              blurRadius: 8,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;

    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: c.isDark ? const Color(0xFF15223B) : const Color(0xFFDCEAFB),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: c.isDark ? c.cardBorder : Colors.white.withValues(alpha: 0.9),
          width: c.borderWidth,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            Positioned.fill(
              child: _useNativeGoogleMap
                  ? GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: LatLng(
                          widget.center.latitude,
                          widget.center.longitude,
                        ),
                        zoom: widget.zoom,
                      ),
                      style: c.isDark ? RafiqMapView.nightMapStyleJson : null,
                      markers: widget.buildGoogleMarkers(),
                      polylines: widget.buildGooglePolylines(),
                      circles: widget.buildGoogleCircles(),
                      gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
                        Factory<OneSequenceGestureRecognizer>(
                          () => EagerGestureRecognizer(),
                        ),
                      },
                      myLocationEnabled: widget.showMyLocationDot,
                      myLocationButtonEnabled: false,
                      zoomControlsEnabled: false,
                      compassEnabled: false,
                      mapToolbarEnabled: false,
                      onMapCreated: (ctrl) {
                        _googleController = ctrl;
                      },
                      onTap: (widget.onTapLatLng != null || widget.onMapTap != null)
                          ? (pos) {
                              widget.onTapLatLng?.call(
                                GeoPoint(pos.latitude, pos.longitude),
                              );
                              widget.onMapTap?.call();
                            }
                          : null,
                    )
                  : _useOpenStreetMap
                  ? fm.FlutterMap(
                      mapController: _osmController,
                      options: fm.MapOptions(
                        initialCenter: ll.LatLng(
                          widget.center.latitude,
                          widget.center.longitude,
                        ),
                        initialZoom: widget.zoom,
                        minZoom: 3,
                        maxZoom: 19,
                        onTap:
                            (widget.onTapLatLng != null ||
                                widget.onMapTap != null)
                            ? (_, pos) {
                                widget.onTapLatLng?.call(
                                  GeoPoint(pos.latitude, pos.longitude),
                                );
                                widget.onMapTap?.call();
                              }
                            : null,
                      ),
                      children: [
                        fm.TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.rafiq.elderlyassistant',
                          tileBuilder: c.isDark
                              ? fm.darkModeTileBuilder
                              : null,
                        ),
                        if (widget.zones.isNotEmpty)
                          fm.CircleLayer(circles: widget.buildOsmCircles()),
                        if (widget.routes.isNotEmpty)
                          fm.PolylineLayer(
                            polylines: widget.buildOsmPolylines(),
                          ),
                        fm.MarkerLayer(
                          markers: [
                            if (widget.showMyLocationDot)
                              _buildBlueLocationDotMarker(widget.center),
                            ...widget.buildOsmMarkers(),
                          ],
                        ),
                      ],
                    )
                  : _InteractivePreviewCanvas(
                      center: widget.center,
                      markers: widget.markers,
                      routes: widget.routes,
                      zones: widget.zones,
                      transformController: _previewTransform,
                      onTap: widget.onMapTap,
                      onTapLatLng: widget.onTapLatLng,
                    ),
            ),
            if (widget.topStartBadge != null)
              PositionedDirectional(
                top: 12,
                start: 12,
                child: widget.topStartBadge!,
              ),
            if (widget.topEndOverlay != null)
              PositionedDirectional(
                top: 12,
                end: 12,
                child: widget.topEndOverlay!,
              ),
            if (widget.bottomStartBadge != null)
              PositionedDirectional(
                bottom: 12,
                start: 12,
                child: widget.bottomStartBadge!,
              ),
            if (_useOpenStreetMap)
              PositionedDirectional(
                bottom: 12,
                end: widget.showRecenterButton ? 68 : 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: c.surface.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Text(
                    '© OpenStreetMap',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: c.textSecondary,
                    ),
                  ),
                ),
              ),
            if (widget.showRecenterButton)
              PositionedDirectional(
                bottom: 12,
                end: 12,
                child: SafeTap(
                  minHeight: 48,
                  minWidth: 48,
                  borderRadius: BorderRadius.circular(24),
                  semanticLabel: 'Recenter map',
                  onTap: _recenter,
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: c.surface.withValues(alpha: 0.94),
                      shape: BoxShape.circle,
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Icon(
                      Icons.my_location_rounded,
                      color: c.primary,
                      size: 22,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _InteractivePreviewCanvas extends StatelessWidget {
  const _InteractivePreviewCanvas({
    required this.center,
    required this.markers,
    required this.routes,
    required this.zones,
    required this.transformController,
    required this.onTap,
    required this.onTapLatLng,
  });

  final GeoPoint center;
  final List<RafiqMapMarker> markers;
  final List<RafiqMapRoute> routes;
  final List<RafiqMapZone> zones;
  final TransformationController transformController;
  final VoidCallback? onTap;
  final ValueChanged<GeoPoint>? onTapLatLng;

  Offset _project(GeoPoint point, Size size, _GeoBounds bounds) {
    final dxRatio = bounds.lngSpan < 1e-6
        ? 0.5
        : (point.longitude - bounds.minLng) / bounds.lngSpan;
    final dyRatio = bounds.latSpan < 1e-6
        ? 0.5
        : 1.0 - ((point.latitude - bounds.minLat) / bounds.latSpan);
    final padX = size.width * 0.16;
    final padY = size.height * 0.20;
    return Offset(
      padX + dxRatio.clamp(0.0, 1.0) * (size.width - 2 * padX),
      padY + dyRatio.clamp(0.0, 1.0) * (size.height - 2 * padY),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final bounds = _GeoBounds.fromItems(
      center: center,
      markers: markers,
      routes: routes,
      zones: zones,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);

        return InteractiveViewer(
          transformationController: transformController,
          minScale: 1.0,
          maxScale: 2.6,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: (onTap != null && onTapLatLng == null) ? onTap : null,
            onTapUp: onTapLatLng == null
                ? null
                : (details) {
                    final dx = size.width <= 0
                        ? 0.5
                        : (details.localPosition.dx / size.width).clamp(
                            0.0,
                            1.0,
                          );
                    final dy = size.height <= 0
                        ? 0.5
                        : (details.localPosition.dy / size.height).clamp(
                            0.0,
                            1.0,
                          );
                    final latDelta = -(dy - 0.5) * 0.008;
                    final lngDelta = (dx - 0.5) * 0.008;
                    onTapLatLng!(
                      GeoPoint(
                        center.latitude + latDelta,
                        center.longitude + lngDelta,
                      ),
                    );
                    onTap?.call();
                  },
            child: CustomPaint(
              size: size,
              painter: _PreviewMapPainter(
                c: c,
                routes: routes,
                zones: zones,
                project: (pt) => _project(pt, size, bounds),
              ),
              child: Stack(
                children: [
                  for (final m in markers)
                    Builder(
                      builder: (context) {
                        final pos = _project(m.position, size, bounds);
                        return Positioned(
                          left: (pos.dx - 22).clamp(6.0, size.width - 52),
                          top: (pos.dy - 22).clamp(6.0, size.height - 52),
                          child: _PinBadge(marker: m),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PinBadge extends StatelessWidget {
  const _PinBadge({required this.marker});

  final RafiqMapMarker marker;

  @override
  Widget build(BuildContext context) {
    final (Color bg, IconData icon) = switch (marker.kind) {
      RafiqMarkerKind.home => (const Color(0xFF2563EB), Icons.home_rounded),
      RafiqMarkerKind.elder => (
        const Color(0xFF3B82F6),
        Icons.person_pin_circle_rounded,
      ),
      RafiqMarkerKind.hospital => (
        const Color(0xFF4F46E5),
        Icons.local_hospital_rounded,
      ),
      RafiqMarkerKind.caregiver => (
        const Color(0xFF16A34A),
        Icons.directions_car_rounded,
      ),
      RafiqMarkerKind.sos => (
        const Color(0xFFE11D48),
        Icons.emergency_share_rounded,
      ),
    };

    final pin = Tooltip(
      message: marker.title,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.5),
          boxShadow: [
            BoxShadow(
              color: bg.withValues(alpha: 0.38),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Icon(icon, color: Colors.white, size: 22),
      ),
    );

    if (marker.onTap != null) {
      return SafeTap(
        minHeight: 48,
        minWidth: 48,
        borderRadius: BorderRadius.circular(24),
        semanticLabel: marker.title,
        onTap: marker.onTap,
        child: Center(child: pin),
      );
    }
    return pin;
  }
}

class _GeoBounds {
  const _GeoBounds({
    required this.minLat,
    required this.maxLat,
    required this.minLng,
    required this.maxLng,
  });

  final double minLat;
  final double maxLat;
  final double minLng;
  final double maxLng;

  double get latSpan => math.max(maxLat - minLat, 0.006);
  double get lngSpan => math.max(maxLng - minLng, 0.006);

  factory _GeoBounds.fromItems({
    required GeoPoint center,
    required List<RafiqMapMarker> markers,
    required List<RafiqMapRoute> routes,
    required List<RafiqMapZone> zones,
  }) {
    final pts = <GeoPoint>[
      center,
      ...markers.map((m) => m.position),
      for (final r in routes) ...r.points,
      ...zones.map((z) => z.center),
    ];
    var minLat = pts.first.latitude;
    var maxLat = pts.first.latitude;
    var minLng = pts.first.longitude;
    var maxLng = pts.first.longitude;

    for (final p in pts) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }

    if ((maxLat - minLat) < 0.004) {
      minLat -= 0.0025;
      maxLat += 0.0025;
    }
    if ((maxLng - minLng) < 0.004) {
      minLng -= 0.0025;
      maxLng += 0.0025;
    }

    return _GeoBounds(
      minLat: minLat,
      maxLat: maxLat,
      minLng: minLng,
      maxLng: maxLng,
    );
  }
}

class _PreviewMapPainter extends CustomPainter {
  const _PreviewMapPainter({
    required this.c,
    required this.routes,
    required this.zones,
    required this.project,
  });

  final RafiqColors c;
  final List<RafiqMapRoute> routes;
  final List<RafiqMapZone> zones;
  final Offset Function(GeoPoint point) project;

  @override
  void paint(Canvas canvas, Size size) {
    final roadPaint = Paint()
      ..color = c.isDark
          ? const Color(0xFF283B5E)
          : Colors.white.withValues(alpha: 0.92)
      ..style = PaintingStyle.fill;
    final subRoadPaint = Paint()
      ..color = c.isDark
          ? const Color(0xFF203152)
          : Colors.white.withValues(alpha: 0.72)
      ..style = PaintingStyle.fill;
    final parkPaint = Paint()
      ..color = c.isDark ? const Color(0xFF193C32) : const Color(0xFFD5F0E1)
      ..style = PaintingStyle.fill;
    final blockPaint = Paint()
      ..color = c.isDark ? const Color(0xFF1D2E4E) : const Color(0xFFE6EDF7)
      ..style = PaintingStyle.fill;

    canvas.drawRect(
      Rect.fromLTWH(0, size.height * 0.42, size.width, 20),
      roadPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * 0.78, size.width, 12),
      subRoadPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.28, 0, 20, size.height),
      roadPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.72, 0, 12, size.height),
      subRoadPaint,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(14, 14, size.width * 0.20, size.height * 0.24),
        const Radius.circular(12),
      ),
      parkPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.77,
          size.height * 0.50,
          size.width * 0.18,
          size.height * 0.23,
        ),
        const Radius.circular(12),
      ),
      parkPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.36,
          14,
          size.width * 0.31,
          size.height * 0.24,
        ),
        const Radius.circular(12),
      ),
      blockPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.36,
          size.height * 0.50,
          size.width * 0.31,
          size.height * 0.22,
        ),
        const Radius.circular(12),
      ),
      blockPaint,
    );

    for (final z in zones) {
      final centerPx = project(z.center);
      final radiusPx = (math.min(size.width, size.height) * 0.31).clamp(
        42.0,
        74.0,
      );
      canvas.drawCircle(
        centerPx,
        radiusPx,
        Paint()
          ..color = z.fillColor
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        centerPx,
        radiusPx,
        Paint()
          ..color = z.strokeColor.withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    for (final r in routes) {
      if (r.points.length < 2) continue;
      final path = Path();
      final first = project(r.points.first);
      path.moveTo(first.dx, first.dy);
      for (var i = 1; i < r.points.length; i++) {
        final next = project(r.points[i]);
        path.lineTo(next.dx, next.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white.withValues(alpha: c.isDark ? 0.32 : 0.90)
          ..style = PaintingStyle.stroke
          ..strokeWidth = r.width + 4.0
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = r.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = r.width.toDouble()
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PreviewMapPainter oldDelegate) {
    return oldDelegate.c != c ||
        oldDelegate.routes != routes ||
        oldDelegate.zones != zones;
  }
}
