import 'package:flutter/material.dart';

import '../../core/widgets/widgets.dart';
import '../../routes.dart';
import '../../services/voice.dart';

/// Accueil de la V1 : une seule page, trois images, un bouton.
class WelcomeV1Screen extends StatefulWidget {
  const WelcomeV1Screen({super.key});

  @override
  State<WelcomeV1Screen> createState() => _WelcomeV1ScreenState();
}

class _WelcomeV1ScreenState extends State<WelcomeV1Screen> {
  static const _voice =
      'Bienvenue sur JammTech. Quand vous prenez un taxi, une moto ou un bus, '
      'vos proches suivent votre trajet. Si vous n’arrivez pas, ils sont alertés. '
      'Appuyez sur Commencer.';

  @override
  void initState() {
    super.initState();
    Voice.instance.guide(_voice);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Gap.page,
              Gap.sm,
              Gap.page,
              Gap.lg,
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const JammLogo(height: 30),
                    const Spacer(),
                    const SpeakButton(_voice),
                  ],
                ),
                const Spacer(),
                Text(
                  'Voyagez\nen sécurité',
                  textAlign: TextAlign.center,
                  style: t.displaySmall?.copyWith(fontSize: 38),
                ),
                const SizedBox(height: Gap.xxl),
                const _Story(
                  icon: Icons.local_taxi_rounded,
                  color: AppColors.brand,
                  text: 'Vous prenez un taxi, une moto, un bus',
                ),
                const _Arrow(),
                const _Story(
                  icon: Icons.family_restroom_rounded,
                  color: AppColors.success,
                  text: 'Vos proches suivent votre trajet',
                ),
                const _Arrow(),
                const _Story(
                  icon: Icons.notifications_active_rounded,
                  color: AppColors.danger,
                  text: 'Pas arrivé ? Ils sont alertés',
                ),
                const Spacer(),
                AppButton(
                  label: 'Commencer',
                  icon: Icons.arrow_forward_rounded,
                  onPressed: () {
                    Voice.instance.stop();
                    Navigator.pushReplacementNamed(context, AppRoutes.login);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Story extends StatelessWidget {
  const _Story({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(Gap.md),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              boxShadow: [
                BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 16),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 32),
          ),
          const SizedBox(width: Gap.md),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.titleMedium),
          ),
        ],
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 4),
    child: Icon(
      Icons.keyboard_arrow_down_rounded,
      color: AppColors.textTertiary,
      size: 28,
    ),
  );
}
