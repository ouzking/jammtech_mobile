import 'package:flutter/material.dart';

/// Jeu de couleurs complet pour un thème (clair ou sombre).
class AppPalette {
  const AppPalette({
    required this.brightness,
    required this.background,
    required this.backgroundElevated,
    required this.surface,
    required this.surfaceHigh,
    required this.surfaceHighest,
    required this.brandBright,
    required this.danger,
    required this.warning,
    required this.success,
    required this.info,
    required this.violet,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.border,
    required this.borderStrong,
  });

  final Brightness brightness;
  final Color background;
  final Color backgroundElevated;
  final Color surface;
  final Color surfaceHigh;
  final Color surfaceHighest;
  final Color brandBright;
  final Color danger;
  final Color warning;
  final Color success;
  final Color info;
  final Color violet;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color border;
  final Color borderStrong;

  bool get isDark => brightness == Brightness.dark;

  /// Nuit : fond du logo, contrastes doux.
  static const dark = AppPalette(
    brightness: Brightness.dark,
    background: Color(0xFF0A0F1E),
    backgroundElevated: Color(0xFF0E1528),
    surface: Color(0xFF0F1729),
    surfaceHigh: Color(0xFF162036),
    surfaceHighest: Color(0xFF1E2A44),
    brandBright: Color(0xFF7FA3FF),
    danger: Color(0xFFFF3B5C),
    warning: Color(0xFFFFB547),
    success: Color(0xFF2EE6A6),
    info: Color(0xFF5CC8FF),
    violet: Color(0xFFA78BFA),
    textPrimary: Color(0xFFF4F6FB),
    textSecondary: Color(0xFFA3ADC2),
    textTertiary: Color(0xFF66718A),
    border: Color(0x14FFFFFF),
    borderStrong: Color(0x24FFFFFF),
  );

  /// Jour : fond clair du logo, cartes blanches, texte marine. Couleurs
  /// d'état plus soutenues pour rester lisibles en plein soleil.
  static const light = AppPalette(
    brightness: Brightness.light,
    background: Color(0xFFF5F7FB),
    backgroundElevated: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFEEF2F8),
    surfaceHighest: Color(0xFFDCE3EE),
    brandBright: Color(0xFF1E5BFF),
    danger: Color(0xFFE5243F),
    warning: Color(0xFFD98200),
    success: Color(0xFF0FA56E),
    info: Color(0xFF0A84D0),
    violet: Color(0xFF7C5CE0),
    textPrimary: Color(0xFF0A0F1E),
    textSecondary: Color(0xFF4A5468),
    textTertiary: Color(0xFF8A93A6),
    border: Color(0x140A0F1E),
    borderStrong: Color(0x260A0F1E),
  );
}

/// Couleurs JammTech — une seule source de vérité.
///
/// Les couleurs neutres et d'état suivent le thème actif ([palette]) ; les
/// couleurs du logo sont identiques dans les deux thèmes.
abstract final class AppColors {
  /// Thème actif, mis à jour par [ThemeController].
  static AppPalette palette = AppPalette.dark;

  static bool get isDark => palette.isDark;

  // Fonds
  static Color get background => palette.background;
  static Color get backgroundElevated => palette.backgroundElevated;
  static Color get surface => palette.surface;
  static Color get surfaceHigh => palette.surfaceHigh;
  static Color get surfaceHighest => palette.surfaceHighest;

  // Marque (bleu du bouclier, identique partout)
  static const brand = Color(0xFF1E5BFF);
  static Color get brandBright => palette.brandBright;
  static const brandDeep = Color(0xFF1443D6);
  static const navy = Color(0xFF0A1F44);

  /// Bleu très clair (liseré du logo sur fond sombre).
  static const brandMist = Color(0xFFBCCEFF);

  // Sémantique
  static Color get danger => palette.danger;
  static const dangerDeep = Color(0xFFB3123A);
  static Color get warning => palette.warning;
  static Color get success => palette.success;
  static Color get info => palette.info;
  static Color get violet => palette.violet;

  // Texte
  static Color get textPrimary => palette.textPrimary;
  static Color get textSecondary => palette.textSecondary;
  static Color get textTertiary => palette.textTertiary;

  // Lignes
  static Color get border => palette.border;
  static Color get borderStrong => palette.borderStrong;

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF5B87FF), brand, brandDeep],
  );

  static const dangerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF5A76), Color(0xFFFF3B5C), dangerDeep],
  );

  static const successGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF34F5B4), Color(0xFF14B88A)],
  );
}
