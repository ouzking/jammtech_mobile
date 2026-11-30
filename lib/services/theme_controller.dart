import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/theme/app_colors.dart';

/// Choix d'apparence : automatique (comme le téléphone), clair ou sombre.
class ThemeController {
  ThemeController._();
  static final instance = ThemeController._();

  static const _key = 'theme_mode';
  final _storage = const FlutterSecureStorage();

  /// Par défaut : suivre le réglage du téléphone.
  final mode = ValueNotifier<ThemeMode>(ThemeMode.system);

  Future<void> load() async {
    try {
      final v = await _storage.read(key: _key);
      mode.value = ThemeMode.values.firstWhere(
        (m) => m.name == v,
        orElse: () => ThemeMode.system,
      );
    } catch (_) {}
  }

  Future<void> set(ThemeMode m) async {
    mode.value = m;
    try {
      await _storage.write(key: _key, value: m.name);
    } catch (_) {}
  }

  String label(ThemeMode m) => switch (m) {
    ThemeMode.system => 'Automatique',
    ThemeMode.light => 'Clair',
    ThemeMode.dark => 'Sombre',
  };

  /// Applique la palette correspondant à la luminosité effective du thème.
  /// Toute l'arborescence est redessinée (y compris les widgets constants,
  /// qui lisent leurs couleurs au moment de la construction) sans perdre
  /// l'écran ni la navigation en cours.
  void sync(Brightness brightness) {
    final target = brightness == Brightness.dark
        ? AppPalette.dark
        : AppPalette.light;
    if (identical(AppColors.palette, target)) return;
    AppColors.palette = target;
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: target.isDark
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarColor: target.backgroundElevated,
        systemNavigationBarIconBrightness: target.isDark
            ? Brightness.light
            : Brightness.dark,
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final root = WidgetsBinding.instance.rootElement;
      if (root == null) return;
      void rebuild(Element e) {
        e.markNeedsBuild();
        e.visitChildren(rebuild);
      }

      rebuild(root);
    });
  }
}
