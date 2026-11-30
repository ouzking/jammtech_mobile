import 'package:flutter/material.dart';

import '../config/features.dart';
import '../theme/app_colors.dart';

/// Emblème JammTech « Transport sécurisé » : bouclier bleu traversé par une
/// route qui file vers l'horizon. Dessiné en vectoriel d'après
/// assets/brand/logo_banner_transport.png : net à toutes les tailles.
///
/// [size] est la largeur ; la hauteur suit le ratio du bouclier.
/// [onDark] ajoute un liseré clair pour que la route reste visible sur fond sombre.
class JammLogoMark extends StatelessWidget {
  const JammLogoMark({
    super.key,
    this.size = 72,
    this.glow = true,
    bool? onDark,
  }) : _onDark = onDark;

  final double size;

  /// Halo bleu sous l'emblème (désactivé pour les icônes plates).
  final bool glow;
  final bool? _onDark;

  /// Par défaut : suit le thème actif.
  bool get onDark => _onDark ?? AppColors.isDark;

  static const aspect = 824 / 668;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'JammTech',
      image: true,
      child: SizedBox(
        width: size,
        height: size * aspect,
        child: CustomPaint(
          painter: _MarkPainter(glow: glow, onDark: onDark),
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.glow, required this.onDark});

  final bool glow;
  final bool onDark;

  static const _road = Color(0xFF0A0F1E);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    Offset p(double x, double y) => Offset(x * w, y * h);
    Path poly(List<Offset> pts) => Path()..addPolygon(pts, true);

    // Bouclier : pointe en haut, épaules arrondies, flancs droits, base en pointe.
    final shield = Path()
      ..moveTo(0.5 * w, 0)
      ..quadraticBezierTo(0.28 * w, 0.10 * h, 0, 0.1117 * h)
      ..lineTo(0, 0.536 * h)
      ..cubicTo(0, 0.80 * h, 0.30 * w, 0.92 * h, 0.5 * w, h)
      ..cubicTo(0.70 * w, 0.92 * h, w, 0.80 * h, w, 0.536 * h)
      ..lineTo(w, 0.1117 * h)
      ..quadraticBezierTo(0.72 * w, 0.10 * h, 0.5 * w, 0)
      ..close();

    if (glow) {
      canvas.drawPath(
        shield.shift(Offset(0, h * 0.04)),
        Paint()
          ..color = AppColors.brand.withValues(alpha: 0.45)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.12),
      );
    }
    canvas.drawPath(shield, Paint()..color = AppColors.brand);

    // La route, découpée par le bouclier.
    canvas.save();
    canvas.clipPath(shield);
    const top = 0.2087;
    const bottom = 1.05;
    // Bas-côtés blancs
    canvas.drawPath(
      poly([p(0.468, top), p(0.532, top), p(0.955, bottom), p(0.045, bottom)]),
      Paint()..color = Colors.white,
    );
    // Chaussée
    canvas.drawPath(
      poly([
        p(0.479, top),
        p(0.521, top),
        p(0.7836, bottom),
        p(0.2164, bottom),
      ]),
      Paint()..color = _road,
    );
    // Ligne centrale en tirets (de plus en plus larges vers le bas)
    final dash = Paint()..color = Colors.white;
    for (final (y0, y1, half) in const [
      (0.2876, 0.3726, 0.0075),
      (0.4272, 0.5182, 0.0100),
      (0.5971, 0.7087, 0.0135),
      (0.8034, 0.9709, 0.0165),
    ]) {
      canvas.drawRect(
        Rect.fromLTRB((0.5 - half) * w, y0 * h, (0.5 + half) * w, y1 * h),
        dash,
      );
    }
    canvas.restore();

    // Liseré clair sur fond sombre (sinon la route se fond dans le fond).
    if (onDark) {
      canvas.drawPath(
        shield,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.03
          ..color = AppColors.brandMist.withValues(alpha: 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.glow != glow || old.onDark != onDark;
}

/// Logotype « JAMMTECH » : JAMM en gras, TECH fin en bleu, et la signature
/// « — TRANSPORT SÉCURISÉ » (V1) ou « TRANSPORT · MAISON · SÉCURITÉ » (V2).
class JammWordmark extends StatelessWidget {
  const JammWordmark({
    super.key,
    this.fontSize = 34,
    this.tagline = true,
    bool? onDark,
  }) : _onDark = onDark;

  final double fontSize;
  final bool tagline;
  final bool? _onDark;

  bool get onDark => _onDark ?? AppColors.isDark;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.displaySmall;
    final taglineStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
      fontSize: (fontSize * 0.3).clamp(9, 14),
      letterSpacing: fontSize * 0.11,
      fontWeight: FontWeight.w500,
      color: onDark ? AppColors.textSecondary : const Color(0xFF4A5468),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'JAMM',
                style: base?.copyWith(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w800,
                  letterSpacing: fontSize * 0.02,
                  color: onDark ? Colors.white : const Color(0xFF0A0F1E),
                ),
              ),
              TextSpan(
                text: 'TECH',
                style: base?.copyWith(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w300,
                  letterSpacing: fontSize * 0.02,
                  // Bleu du logo ; un ton plus clair sur fond sombre (lisibilité).
                  color: onDark ? const Color(0xFF4F80FF) : AppColors.brand,
                ),
              ),
            ],
          ),
        ),
        if (tagline) ...[
          SizedBox(height: fontSize * 0.22),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!Features.home) ...[
                Container(
                  width: fontSize * 0.75,
                  height: (fontSize * 0.045).clamp(1.5, 3),
                  color: AppColors.brand,
                ),
                SizedBox(width: fontSize * 0.3),
              ],
              Text(
                Features.home
                    ? 'TRANSPORT · MAISON · SÉCURITÉ'
                    : 'TRANSPORT SÉCURISÉ',
                style: taglineStyle,
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Logo horizontal complet (emblème + logotype), comme sur la bannière.
class JammLogo extends StatelessWidget {
  const JammLogo({super.key, this.height = 48, this.tagline = false});

  final double height;
  final bool tagline;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        JammLogoMark(size: height / JammLogoMark.aspect, glow: false),
        SizedBox(width: height * 0.32),
        JammWordmark(fontSize: height * 0.52, tagline: tagline),
      ],
    );
  }
}
