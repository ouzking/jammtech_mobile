import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:jammtech/core/config/features.dart';
import 'package:jammtech/core/utils/validators.dart';
import 'package:jammtech/main.dart';
import 'package:jammtech/routes.dart';
import 'package:jammtech/screens/v1/v1_widgets.dart';
import 'package:jammtech/services/voice.dart';

void main() {
  // Pas de téléchargement de polices ni de synthèse vocale pendant les tests.
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    Voice.instance.autoSpeak.value = false;
  });

  void phoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  test('la V1 publie le Transport seul (maison masquée)', () {
    expect(Features.home, isFalse);
  });

  group('Validators', () {
    test('phone accepte les numéros sénégalais valides', () {
      expect(Validators.phone('77 123 45 67'), isNull);
      expect(Validators.phone('338234567'), isNull);
      expect(Validators.phone('12345'), isNotNull);
      expect(Validators.phone(''), isNotNull);
    });

    test('password exige 8 caractères', () {
      expect(Validators.password('court'), isNotNull);
      expect(Validators.password('suffisant'), isNull);
    });

    test('passwordStrength progresse avec la complexité', () {
      expect(Validators.passwordStrength(''), 0);
      expect(
        Validators.passwordStrength('Abcdef12!xyz'),
        greaterThan(Validators.passwordStrength('abcdefgh')),
      );
    });
  });

  testWidgets('accueil V1 : une page, un bouton', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(
      const JammTechApp(initialRoute: AppRoutes.onboarding),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Voyagez'), findsOneWidget);
    expect(find.text('Commencer'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('connexion : numéro tapé au pavé, sans mot de passe', (
    tester,
  ) async {
    phoneSize(tester);
    await tester.pumpWidget(const JammTechApp(initialRoute: AppRoutes.login));
    await tester.pumpAndSettle();

    expect(find.text('Votre numéro'), findsOneWidget);
    expect(find.byType(TextField), findsNothing); // aucun champ texte à remplir
    for (final d in '771234567'.split('')) {
      await tester.tap(
        find.descendant(of: find.byType(BigNumPad), matching: find.text(d)),
      );
      await tester.pump();
    }
    expect(find.text('77 123 45 67'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('écran principal : quatre gros boutons', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(const JammTechApp(initialRoute: AppRoutes.home));
    await tester.pump(const Duration(seconds: 1));

    for (final label in ['Trajet', 'SOS', 'Proches', 'Urgences']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('Vous partez ?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('trajet : une question par écran', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(
      const JammTechApp(initialRoute: AppRoutes.startTrip),
    );
    await tester.pumpAndSettle();

    expect(find.text('Comment voyagez-vous ?'), findsOneWidget);
    await tester.tap(find.text('Taxi'));
    await tester.pumpAndSettle();
    expect(find.text('Où allez-vous ?'), findsOneWidget);
    expect(find.text('Maison'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('les écrans de profil sont routés', (tester) async {
    for (final route in [
      AppRoutes.settings,
      AppRoutes.security,
      AppRoutes.securityCodes,
      AppRoutes.notifications,
      AppRoutes.help,
    ]) {
      await tester.pumpWidget(
        JammTechApp(key: UniqueKey(), initialRoute: route),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: route);
      expect(find.byType(Scaffold), findsWidgets, reason: route);
    }
  });
}
