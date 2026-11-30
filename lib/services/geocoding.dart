import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Résultat de recherche d'un lieu.
class PlaceResult {
  const PlaceResult({
    required this.name,
    required this.detail,
    required this.point,
  });

  final String name;
  final String detail;
  final LatLng point;
}

/// Recherche d'adresses et de lieux (OpenStreetMap / Nominatim), limitée au
/// Sénégal et favorisant la région de Dakar.
///
/// Production : passer par un fournisseur dédié ou un service hébergé par
/// JammTech (la politique d'usage de Nominatim limite à 1 requête/seconde).
class Geocoding {
  Geocoding._();
  static final instance = Geocoding._();

  static const _host = 'nominatim.openstreetmap.org';
  static const _headers = {
    'User-Agent': 'JammTech/1.0 (sn.jammtech.app)',
    'Accept-Language': 'fr',
  };

  Future<List<PlaceResult>> search(String query) async {
    final q = query.trim();
    if (q.length < 3) return const [];
    final uri = Uri.https(_host, '/search', {
      'q': q,
      'format': 'jsonv2',
      'countrycodes': 'sn',
      'limit': '6',
      'addressdetails': '1',
      // Région de Dakar en priorité (sans exclure le reste du pays).
      'viewbox': '-17.56,14.90,-17.12,14.62',
    });
    try {
      final res = await http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return const [];
      final list = jsonDecode(utf8.decode(res.bodyBytes)) as List;
      return [
        for (final r in list.cast<Map<String, dynamic>>())
          PlaceResult(
            name: _shortName(r),
            detail: _detail(r),
            point: LatLng(
              double.parse(r['lat'] as String),
              double.parse(r['lon'] as String),
            ),
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Nom lisible d'un point (« Rue 10, Médina »), ou `null`.
  Future<String?> reverse(LatLng p) async {
    final uri = Uri.https(_host, '/reverse', {
      'lat': '${p.latitude}',
      'lon': '${p.longitude}',
      'format': 'jsonv2',
      'zoom': '17',
      'addressdetails': '1',
    });
    try {
      final res = await http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final r = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final name = _shortName(r);
      return name.isEmpty ? null : name;
    } catch (_) {
      return null;
    }
  }

  static String _shortName(Map<String, dynamic> r) {
    final name = (r['name'] as String?)?.trim() ?? '';
    final a = (r['address'] as Map?)?.cast<String, dynamic>() ?? const {};
    final area =
        a['suburb'] ?? a['neighbourhood'] ?? a['quarter'] ?? a['city_district'];
    if (name.isNotEmpty) return area == null ? name : '$name, $area';
    final road = a['road'] as String?;
    if (road != null) return area == null ? road : '$road, $area';
    return (r['display_name'] as String? ?? '').split(',').take(2).join(',');
  }

  static String _detail(Map<String, dynamic> r) {
    final parts = (r['display_name'] as String? ?? '').split(',');
    return parts.skip(1).take(3).map((s) => s.trim()).join(', ');
  }
}
