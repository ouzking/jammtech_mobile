// Captures des écrans V1 en thème clair et sombre (contrôle visuel).
// Lancer : flutter test tool/render_screens_test.dart
// Les textes s'affichent en blocs (police de test) : seules les couleurs
// et la mise en page comptent ici.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:jammtech/main.dart';
import 'package:jammtech/routes.dart';
import 'package:jammtech/services/theme_controller.dart';
import 'package:jammtech/services/voice.dart';

Future<void> _shot(WidgetTester tester, String route, String path) async {
  await tester.pumpWidget(JammTechApp(key: UniqueKey(), initialRoute: route));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byType(RepaintBoundary).first,
    );
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    Voice.instance.autoSpeak.value = false;
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('écrans V1 (${mode.name})', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      ThemeController.instance.mode.value = mode;

      for (final (route, name) in [
        (AppRoutes.onboarding, 'welcome'),
        (AppRoutes.login, 'login'),
        (AppRoutes.home, 'home'),
        (AppRoutes.startTrip, 'trip'),
        (AppRoutes.profile, 'profile'),
      ]) {
        await _shot(tester, route, 'build/shots/${mode.name}_$name.png');
      }
    });
  }
}
