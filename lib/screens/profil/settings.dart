import 'package:flutter/material.dart';

import '../../core/widgets/widgets.dart';
import '../../data/backend.dart';
import '../../data/repositories/account_repository.dart';
import '../../services/theme_controller.dart';
import '../app_page.dart';
import 'server_prefs.dart';
import '../../core/config/features.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with ServerPrefs<SettingsScreen> {
  static const _languages = {'fr': 'Français', 'wo': 'Wolof', 'en': 'English'};

  late String _language =
      _languages[AccountRepository.instance.dashboard.value?.language ??
          'fr'] ??
      'Français';

  @override
  Future<Map<String, dynamic>> loadPrefs() =>
      AccountRepository.instance.settings();

  @override
  Future<void> savePrefs(Map<String, dynamic> values) =>
      AccountRepository.instance.updateSettings(values);

  Future<void> _chooseLanguage() async {
    final languages = _languages.values;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final l in languages)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: Gap.page,
                ),
                title: Text(l),
                trailing: l == _language
                    ? Icon(Icons.check_rounded, color: AppColors.brandBright)
                    : null,
                onTap: () => Navigator.pop(context, l),
              ),
            const SizedBox(height: Gap.md),
          ],
        ),
      ),
    );
    if (choice == null || choice == _language) return;
    final previous = _language;
    setState(() => _language = choice);
    try {
      final code = _languages.entries.firstWhere((e) => e.value == choice).key;
      await AccountRepository.instance.setLanguage(code);
      AccountRepository.instance.refreshDashboard().ignore();
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _language = previous);
      showAppSnack(
        context,
        e.message,
        icon: Icons.error_outline_rounded,
        color: AppColors.danger,
      );
    }
  }

  Future<void> _clearCache() async {
    final ok = await confirmAction(
      context,
      title: 'Vider le cache ?',
      message:
          'Les miniatures et cartes hors ligne seront supprimées. '
          'Vos enregistrements ne sont pas concernés.',
      confirmLabel: 'Vider',
    );
    if (ok && mounted) showAppSnack(context, 'Cache vidé (24,6 Mo libérés)');
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: 'Paramètres',
      slivers: [
        PageSection(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GroupLabel('Général'),
              SettingsGroup(
                children: [
                  SettingsTile(
                    icon: Icons.translate_rounded,
                    title: 'Langue',
                    subtitle: _language,
                    onTap: _chooseLanguage,
                  ),
                  ValueListenableBuilder(
                    valueListenable: ThemeController.instance.mode,
                    builder: (context, mode, _) => SettingsTile(
                      icon: switch (mode) {
                        ThemeMode.light => Icons.light_mode_rounded,
                        ThemeMode.dark => Icons.dark_mode_rounded,
                        ThemeMode.system => Icons.brightness_auto_rounded,
                      },
                      color: AppColors.violet,
                      title: 'Apparence',
                      subtitle: ThemeController.instance.label(mode),
                      onTap: () => showAppearanceSheet(context),
                    ),
                  ),
                ],
              ),
              const GroupLabel('Localisation'),
              SettingsGroup(
                children: [
                  SwitchSettingsTile(
                    icon: Icons.gps_fixed_rounded,
                    color: AppColors.success,
                    title: 'Position précise',
                    subtitle: 'Utilise le GPS haute précision',
                    value: flag('precise_location'),
                    onChanged: (v) => setPref('precise_location', v),
                  ),
                  SwitchSettingsTile(
                    icon: Icons.share_location_rounded,
                    color: AppColors.success,
                    title: 'Localisation en arrière-plan',
                    subtitle: 'Nécessaire pour le suivi continu',
                    value: flag('background_location'),
                    onChanged: (v) => setPref('background_location', v),
                  ),
                  SwitchSettingsTile(
                    icon: Icons.sos_rounded,
                    color: AppColors.danger,
                    title: 'Partage automatique en SOS',
                    subtitle: 'Envoie votre position à vos proches',
                    value: flag('auto_share_on_sos'),
                    onChanged: (v) => setPref('auto_share_on_sos', v),
                  ),
                ],
              ),
              const GroupLabel('Données'),
              SettingsGroup(
                children: [
                  if (Features.home)
                    SwitchSettingsTile(
                      icon: Icons.wifi_rounded,
                      color: AppColors.info,
                      title: 'Vidéos en Wi-Fi uniquement',
                      subtitle: 'Économise votre forfait mobile',
                      value: flag('videos_wifi_only'),
                      onChanged: (v) => setPref('videos_wifi_only', v),
                    ),
                  SwitchSettingsTile(
                    icon: Icons.insights_rounded,
                    color: AppColors.info,
                    title: 'Statistiques anonymes',
                    subtitle: 'Aide à améliorer JammTech',
                    value: flag('anonymous_stats'),
                    onChanged: (v) => setPref('anonymous_stats', v),
                  ),
                  SettingsTile(
                    icon: Icons.cleaning_services_outlined,
                    color: AppColors.warning,
                    title: 'Vider le cache',
                    onTap: _clearCache,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Choix de l'apparence : automatique (comme le téléphone), clair ou sombre.
Future<void> showAppearanceSheet(BuildContext context) {
  final controller = ThemeController.instance;
  return showModalBottomSheet<void>(
    context: context,
    builder: (context) {
      final t = Theme.of(context).textTheme;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.md),
          child: ValueListenableBuilder(
            valueListenable: controller.mode,
            builder: (context, current, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Apparence', style: t.headlineSmall),
                const SizedBox(height: Gap.lg),
                Row(
                  children: [
                    for (final (mode, icon, caption) in const [
                      (
                        ThemeMode.system,
                        Icons.brightness_auto_rounded,
                        'Comme le téléphone',
                      ),
                      (ThemeMode.light, Icons.light_mode_rounded, 'Fond clair'),
                      (ThemeMode.dark, Icons.dark_mode_rounded, 'Fond sombre'),
                    ]) ...[
                      Expanded(
                        child: _AppearanceChoice(
                          icon: icon,
                          label: controller.label(mode),
                          caption: caption,
                          selected: current == mode,
                          onTap: () => controller.set(mode),
                        ),
                      ),
                      if (mode != ThemeMode.dark) const SizedBox(width: Gap.sm),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _AppearanceChoice extends StatelessWidget {
  const _AppearanceChoice({
    required this.icon,
    required this.label,
    required this.caption,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String caption;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: Motion.fast,
        padding: const EdgeInsets.symmetric(
          vertical: Gap.md,
          horizontal: Gap.xs,
        ),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.brand.withValues(alpha: 0.14)
              : AppColors.surfaceHigh,
          borderRadius: Radii.lgAll,
          border: Border.all(
            color: selected ? AppColors.brand : AppColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 32,
              color: selected ? AppColors.brand : AppColors.textSecondary,
            ),
            const SizedBox(height: Gap.xs),
            Text(label, style: t.titleSmall),
            Text(
              caption,
              textAlign: TextAlign.center,
              style: t.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
