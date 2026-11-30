import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/backend.dart';
import 'local_security.dart';
import 'location_service.dart';

enum UnlockOutcome { ok, invalid, locked }

class UnlockResult {
  const UnlockResult(this.outcome, [this.message]);

  final UnlockOutcome outcome;
  final String? message;

  bool get ok => outcome == UnlockOutcome.ok;
}

/// Déverrouillage de l'application avec le code secret.
///
/// ⚠️ Code de détresse : il ouvre l'application **exactement** comme le code
/// secret (même réponse, même délai, même écran) ; le serveur envoie seul
/// l'alerte silencieuse. Aucune branche de ce fichier ne distingue les deux.
abstract final class UnlockService {
  /// En ligne : `app-unlock` (avec la position, à chaque fois).
  /// Hors ligne : empreintes locales, puis envoi différé au serveur.
  static Future<UnlockResult> attempt(String code) async {
    final local = LocalSecurity.instance;
    if (!Backend.enabled || Backend.uid == null) {
      return await local.checkPin(code)
          ? const UnlockResult(UnlockOutcome.ok)
          : const UnlockResult(UnlockOutcome.invalid, 'Code incorrect');
    }

    final p = await _position();
    try {
      await Backend.invoke(
        'app-unlock',
        body: {'code': code, 'lat': ?p?.$1, 'lng': ?p?.$2},
      ).timeout(const Duration(seconds: 6));
      return const UnlockResult(UnlockOutcome.ok);
    } catch (e) {
      final err = e is TimeoutException
          ? const AppException('', network: true)
          : toAppException(e);
      if (err.code == 'invalid_code' || err.status == 401) {
        return UnlockResult(UnlockOutcome.invalid, err.message);
      }
      if (err.code == 'locked' || err.status == 429) {
        return UnlockResult(UnlockOutcome.locked, err.message);
      }
      // 412 : aucun code enregistré sur le serveur → on laisse entrer.
      if (err.code == 'no_secret_code' || err.status == 412) {
        return const UnlockResult(UnlockOutcome.ok);
      }
      // Réseau indisponible : vérification locale.
      if (await local.checkPin(code)) {
        await local.savePendingUnlock(code);
        return const UnlockResult(UnlockOutcome.ok);
      }
      return const UnlockResult(UnlockOutcome.invalid, 'Code incorrect');
    }
  }

  /// Transmet un déverrouillage fait hors ligne (au retour du réseau).
  static Future<void> flushPending() async {
    if (!Backend.enabled || Backend.uid == null) return;
    final local = LocalSecurity.instance;
    final code = await local.takePendingUnlock();
    if (code == null) return;
    final p = await _position();
    try {
      await Backend.invoke(
        'app-unlock',
        body: {'code': code, 'lat': ?p?.$1, 'lng': ?p?.$2},
      );
    } catch (e) {
      final err = toAppException(e);
      // Toujours pas de réseau : on réessaiera plus tard.
      if (err.network || err.status == null || err.status! >= 500) {
        await local.savePendingUnlock(code);
      }
      if (kDebugMode) debugPrint('flushPending : $e');
    }
  }

  /// Position en 2 s maximum (même délai quel que soit le code).
  static Future<(double, double)?> _position() async {
    try {
      final p =
          await LocationService.instance.currentPosition().timeout(
            const Duration(seconds: 2),
          ) ??
          LocationService.instance.lastPosition.value;
      return p == null ? null : (p.latitude, p.longitude);
    } catch (_) {
      final p = LocationService.instance.lastPosition.value;
      return p == null ? null : (p.latitude, p.longitude);
    }
  }
}
