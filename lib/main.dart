import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/theme/app_theme.dart';
import 'data/backend.dart';
import 'routes.dart';
import 'screens/app_lock.dart';
import 'services/app_navigator.dart';
import 'services/local_security.dart';
import 'services/push_service.dart';
import 'services/theme_controller.dart';
import 'services/unlock_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Portrait uniquement (comme Wave) : les gros boutons restent toujours au
  // même endroit, et les écrans ne débordent jamais en paysage.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF0E1528),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  await Backend.init();
  await PushService.instance.init();
  await LocalSecurity.instance.load();
  await ThemeController.instance.load();
  // Déverrouillage hors ligne (détresse comprise) transmis au retour.
  LocalSecurity.instance.onResumed = () =>
      UnlockService.flushPending().ignore();
  // Verrouillage après 1 minute en arrière-plan (si un PIN est défini).
  LocalSecurity.instance.onLockRequired = () {
    appNavigator?.push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => AppLockScreen(
          onUnlocked: () => Navigator.pop(context),
          onSos: () => Navigator.pushNamed(context, AppRoutes.sos),
        ),
      ),
    );
  };
  runApp(const JammTechApp());
}

final _light = AppTheme.light;
final _dark = AppTheme.dark;

class JammTechApp extends StatelessWidget {
  const JammTechApp({super.key, this.initialRoute = AppRoutes.splash});

  final String initialRoute;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: ThemeController.instance.mode,
      builder: (context, mode, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'JammTech',
        navigatorKey: appNavigatorKey,
        theme: _light,
        darkTheme: _dark,
        themeMode: mode,
        initialRoute: initialRoute,
        routes: appRoutes,
        onGenerateRoute: onGenerateRoute,
        // La palette suit la luminosité effective (choix de l'utilisateur
        // ou réglage du téléphone en mode automatique).
        builder: (context, child) {
          ThemeController.instance.sync(Theme.of(context).brightness);
          return child!;
        },
      ),
    );
  }
}
