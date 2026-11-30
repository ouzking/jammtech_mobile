// Génère les images de marque (icônes de l'application) à partir du logo
// vectoriel. Lancer : flutter test tool/render_brand_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:jammtech/core/widgets/brand_logo.dart';

Future<void> _render(
  WidgetTester tester,
  Widget child,
  Size size,
  String path,
) async {
  final key = GlobalKey();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: key,
        child: SizedBox.fromSize(size: size, child: child),
      ),
    ),
  );
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

/// Fond clair du logo « Transport sécurisé ».
const _light = Color(0xFFF5F7FB);

void main() {
  testWidgets('icônes de marque', (tester) async {
    addTearDown(tester.view.reset);

    // Icône carrée pleine (iOS, Android ancienne génération, stores) :
    // fond clair, comme le logo officiel.
    await _render(
      tester,
      const ColoredBox(
        color: _light,
        child: Center(
          child: JammLogoMark(size: 560, glow: false, onDark: false),
        ),
      ),
      const Size(1024, 1024),
      'assets/brand/app_icon_1024.png',
    );

    // Premier plan de l'icône adaptative Android : zone sûre ≈ 61 %.
    await _render(
      tester,
      const Center(child: JammLogoMark(size: 480, glow: false, onDark: false)),
      const Size(1024, 1024),
      'assets/brand/app_icon_foreground_1024.png',
    );

    // Emblème pour l'écran de lancement (fond sombre : avec liseré).
    await _render(
      tester,
      const Center(child: JammLogoMark(size: 640, glow: false)),
      const Size(668, 824),
      'assets/brand/logo_mark.png',
    );

    // Emblème sur fond clair, pour comparaison avec le logo officiel.
    await _render(
      tester,
      const ColoredBox(
        color: _light,
        child: Center(
          child: JammLogoMark(size: 668, glow: false, onDark: false),
        ),
      ),
      const Size(668, 824),
      'build/brand_check.png',
    );
  });
}
