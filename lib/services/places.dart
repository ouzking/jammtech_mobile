import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Lieu enregistré par l'utilisateur (« Maison », « Travail »…).
class SavedPlace {
  const SavedPlace(this.key, this.label, this.lat, this.lng);

  factory SavedPlace.fromJson(Map<String, dynamic> j) => SavedPlace(
    j['key'] as String,
    j['label'] as String,
    (j['lat'] as num).toDouble(),
    (j['lng'] as num).toDouble(),
  );

  final String key;
  final String label;
  final double lat;
  final double lng;

  Map<String, dynamic> toJson() => {
    'key': key,
    'label': label,
    'lat': lat,
    'lng': lng,
  };

  IconData get icon => switch (key) {
    'home' => Icons.home_rounded,
    'work' => Icons.work_rounded,
    'school' => Icons.school_rounded,
    'market' => Icons.storefront_rounded,
    _ => Icons.place_rounded,
  };
}

/// Lieux favoris, stockés sur l'appareil uniquement : un départ de trajet en
/// un geste, sans rien écrire.
class Places {
  Places._();
  static final instance = Places._();

  static const _key = 'saved_places';
  final _storage = const FlutterSecureStorage();

  final places = ValueNotifier<List<SavedPlace>>(const []);

  /// Lieux proposés par défaut (à placer sur la carte une première fois).
  static const presets = [
    ('home', 'Maison'),
    ('work', 'Travail'),
    ('school', 'École'),
    ('market', 'Marché'),
  ];

  Future<void> load() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null) return;
      places.value = [
        for (final p in jsonDecode(raw) as List)
          SavedPlace.fromJson((p as Map).cast<String, dynamic>()),
      ];
    } catch (_) {}
  }

  SavedPlace? byKey(String key) {
    for (final p in places.value) {
      if (p.key == key) return p;
    }
    return null;
  }

  Future<void> save(SavedPlace place) async {
    places.value = [
      for (final p in places.value)
        if (p.key != place.key) p,
      place,
    ];
    try {
      await _storage.write(
        key: _key,
        value: jsonEncode([for (final p in places.value) p.toJson()]),
      );
    } catch (_) {}
  }
}
