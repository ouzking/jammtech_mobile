import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Verrouillage de l'application : code secret, biométrie, verrouillage auto.
///
/// En ligne, le code est vérifié par le serveur (`app-unlock`). Hors ligne,
/// l'application compare des **empreintes** (SHA-256 salées) du code secret et
/// du code de détresse, conservées dans le stockage chiffré du système
/// (Keystore / Keychain) — jamais les codes eux-mêmes.
class LocalSecurity with WidgetsBindingObserver {
  LocalSecurity._();
  static final instance = LocalSecurity._();

  static const _kPin =
      'app_pin'; // ancien stockage en clair (migré au chargement)
  static const _kSecret = 'secret_hash';
  static const _kDuress = 'duress_hash';
  static const _kPending = 'pending_unlock';
  static const _kBio = 'biometrics_enabled';
  static const _kAutoLock = 'auto_lock_enabled';
  static const autoLockAfter = Duration(minutes: 1);

  final _storage = const FlutterSecureStorage();
  final _auth = LocalAuthentication();

  bool pinEnabled = false;
  bool biometricsEnabled = false;
  bool autoLock = true;
  DateTime? _pausedAt;

  /// Appelé quand l'app doit être verrouillée (retour après 1 min).
  VoidCallback? onLockRequired;

  /// Appelé à chaque retour au premier plan (envois différés…).
  VoidCallback? onResumed;

  Future<void> load() async {
    try {
      // Migration : ancien code en clair → empreinte.
      final legacy = await _storage.read(key: _kPin);
      if (legacy != null) {
        await _storage.write(key: _kSecret, value: _hash(legacy));
        await _storage.delete(key: _kPin);
      }
      pinEnabled = await _storage.containsKey(key: _kSecret);
      biometricsEnabled = await _storage.read(key: _kBio) == 'true';
      autoLock = await _storage.read(key: _kAutoLock) != 'false';
    } catch (e) {
      if (kDebugMode) debugPrint('LocalSecurity.load : $e');
    }
    WidgetsBinding.instance.addObserver(this);
  }

  static String _hash(String code) =>
      sha256.convert(utf8.encode('jammtech:unlock:$code')).toString();

  /// Enregistre l'empreinte du code secret (déverrouillage hors ligne).
  Future<void> setPin(String pin) async {
    await _storage.write(key: _kSecret, value: _hash(pin));
    pinEnabled = true;
  }

  /// Empreinte du code de détresse (`null` = supprimé).
  Future<void> setDuress(String? code) async {
    if (code == null || code.isEmpty) {
      await _storage.delete(key: _kDuress);
    } else {
      await _storage.write(key: _kDuress, value: _hash(code));
    }
  }

  Future<void> removePin() async {
    await _storage.delete(key: _kSecret);
    await _storage.delete(key: _kDuress);
    await _storage.delete(key: _kBio);
    pinEnabled = false;
    biometricsEnabled = false;
  }

  /// Vérification hors ligne : vrai pour le code secret **et** pour le code
  /// de détresse (l'application doit réagir exactement de la même façon).
  Future<bool> checkPin(String pin) async {
    final h = _hash(pin);
    return await _storage.read(key: _kSecret) == h ||
        await _storage.read(key: _kDuress) == h;
  }

  /// Déverrouillage fait hors ligne, à transmettre au serveur dès que possible
  /// (sinon une détresse hors ligne ne déclencherait jamais d'alerte).
  Future<void> savePendingUnlock(String code) =>
      _storage.write(key: _kPending, value: code);

  Future<String?> takePendingUnlock() async {
    final c = await _storage.read(key: _kPending);
    if (c != null) await _storage.delete(key: _kPending);
    return c;
  }

  Future<bool> biometricsAvailable() async {
    try {
      return await _auth.canCheckBiometrics && await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }

  Future<void> setBiometrics(bool v) async {
    await _storage.write(key: _kBio, value: '$v');
    biometricsEnabled = v;
  }

  Future<void> setAutoLock(bool v) async {
    await _storage.write(key: _kAutoLock, value: '$v');
    autoLock = v;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      onResumed?.call();
      final away = _pausedAt == null
          ? Duration.zero
          : DateTime.now().difference(_pausedAt!);
      _pausedAt = null;
      if (pinEnabled && autoLock && away >= autoLockAfter) {
        onLockRequired?.call();
      }
    }
  }
}
