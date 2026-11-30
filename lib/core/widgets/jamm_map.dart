import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../theme/app_colors.dart';

export 'package:flutter_map/flutter_map.dart'
    show MapController, MapOptions, Marker, Polyline, CircleMarker;
export 'package:latlong2/latlong.dart' show LatLng;

/// Centre de Dakar, position par défaut.
const dakar = LatLng(14.7167, -17.4677);

/// Carte OpenStreetMap aux couleurs de l'application (sans clé ni facturation).
///
/// Production : utiliser un fournisseur de tuiles (MapTiler, Stadia…) ou un
/// serveur JammTech — les serveurs OSM ne sont pas faits pour un usage intensif.
class JammMap extends StatelessWidget {
  const JammMap({
    super.key,
    this.controller,
    this.center = dakar,
    this.zoom = 14,
    this.markers = const [],
    this.polylines = const [],
    this.circles = const [],
    this.onTap,
    this.onPositionChanged,
    this.interactive = true,
  });

  final MapController? controller;
  final LatLng center;
  final double zoom;
  final List<Marker> markers;
  final List<Polyline> polylines;
  final List<CircleMarker> circles;
  final void Function(LatLng point)? onTap;
  final void Function(LatLng center)? onPositionChanged;
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: center,
        initialZoom: zoom,
        minZoom: 5,
        maxZoom: 19,
        backgroundColor: AppColors.background,
        interactionOptions: InteractionOptions(
          flags: interactive
              ? InteractiveFlag.all & ~InteractiveFlag.rotate
              : InteractiveFlag.none,
        ),
        onTap: onTap == null ? null : (_, p) => onTap!(p),
        onPositionChanged: onPositionChanged == null
            ? null
            : (camera, _) => onPositionChanged!(camera.center),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'sn.jammtech.app',
          // Tuiles assombries pour rester dans la charte (mode nuit).
          tileBuilder: AppColors.isDark ? darkModeTileBuilder : null,
        ),
        if (circles.isNotEmpty) CircleLayer(circles: circles),
        if (polylines.isNotEmpty) PolylineLayer(polylines: polylines),
        if (markers.isNotEmpty) MarkerLayer(markers: markers),
        const SimpleAttributionWidget(
          source: Text('© OpenStreetMap'),
          backgroundColor: Color(0xAA0A0F1E),
        ),
      ],
    );
  }
}

/// Repère rond de couleur (personne, destination…).
Marker dotMarker(
  LatLng p, {
  Color color = AppColors.brand,
  IconData? icon,
  double size = 40,
}) {
  return Marker(
    point: p,
    width: size,
    height: size,
    child: Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 12),
        ],
      ),
      child: icon == null
          ? null
          : Icon(icon, color: Colors.white, size: size * 0.5),
    ),
  );
}

/// Appelle [onReady] après le premier affichage de la carte (le contrôleur
/// n'est utilisable qu'une fois la carte construite).
class FlutterMapReady extends StatefulWidget {
  const FlutterMapReady({
    super.key,
    required this.child,
    required this.onReady,
  });

  final Widget child;
  final VoidCallback onReady;

  @override
  State<FlutterMapReady> createState() => _FlutterMapReadyState();
}

class _FlutterMapReadyState extends State<FlutterMapReady> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onReady();
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
