import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/widgets/widgets.dart';
import '../../services/voice.dart';

/// Gros bouton rond + un mot (façon Wave) : lisible sans savoir lire,
/// grâce à l'icône et à la couleur.
class BigAction extends StatelessWidget {
  const BigAction({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.speak,
    this.size = 72,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  /// Phrase lue par un appui long (aide vocale).
  final String? speak;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      onLongPress: () => Voice.instance.say(speak ?? label),
      semanticLabel: label,
      scale: 0.92,
      child: SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color.lerp(color, Colors.white, 0.18)!, color],
                ),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.4),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                    spreadRadius: -4,
                  ),
                ],
              ),
              child: Icon(icon, color: Colors.white, size: size * 0.46),
            ),
            const SizedBox(height: Gap.xs),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

/// Grande tuile de choix (icône + mot), pour les étapes « une question par écran ».
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.color = AppColors.brand,
    this.caption,
  });

  final IconData icon;
  final String label;
  final String? caption;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      onLongPress: () => Voice.instance.say(label),
      semanticLabel: label,
      child: AnimatedContainer(
        duration: Motion.fast,
        padding: const EdgeInsets.all(Gap.sm),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.2) : AppColors.surface,
          borderRadius: Radii.lgAll,
          border: Border.all(
            color: selected ? color : AppColors.border,
            width: selected ? 2.5 : 1,
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 44,
                    color: selected ? color : AppColors.textPrimary,
                  ),
                  const SizedBox(height: Gap.xs),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (caption != null)
                    Text(
                      caption!,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            if (selected)
              Positioned(
                top: 0,
                right: 0,
                child: Icon(Icons.check_circle_rounded, color: color),
              ),
          ],
        ),
      ),
    );
  }
}

/// Page d'étape : une seule question, gros titre, aide vocale, bouton en bas.
class StepPage extends StatefulWidget {
  const StepPage({
    super.key,
    required this.title,
    required this.child,
    this.voice,
    this.step,
    this.steps,
    this.button,
    this.onBack,
    this.scroll = true,
  });

  final String title;

  /// Phrase lue à l'ouverture (si le guidage vocal est actif) et par 🔊.
  final String? voice;
  final int? step;
  final int? steps;
  final Widget child;
  final Widget? button;
  final VoidCallback? onBack;
  final bool scroll;

  @override
  State<StepPage> createState() => _StepPageState();
}

class _StepPageState extends State<StepPage> {
  @override
  void initState() {
    super.initState();
    if (widget.voice != null) Voice.instance.guide(widget.voice!);
  }

  @override
  void didUpdateWidget(StepPage old) {
    super.didUpdateWidget(old);
    if (widget.voice != null && widget.voice != old.voice) {
      Voice.instance.guide(widget.voice!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.page),
      child: widget.child,
    );
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Gap.md,
                  Gap.xs,
                  Gap.md,
                  Gap.sm,
                ),
                child: Row(
                  children: [
                    GlassIconButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: 'Retour',
                      onPressed:
                          widget.onBack ?? () => Navigator.maybePop(context),
                    ),
                    const SizedBox(width: Gap.md),
                    if (widget.step != null && widget.steps != null)
                      Expanded(
                        child: Row(
                          children: [
                            for (var i = 1; i <= widget.steps!; i++) ...[
                              Expanded(
                                child: AnimatedContainer(
                                  duration: Motion.medium,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: i <= widget.step!
                                        ? AppColors.brand
                                        : AppColors.surfaceHighest,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                              if (i < widget.steps!) const SizedBox(width: 6),
                            ],
                          ],
                        ),
                      )
                    else
                      const Spacer(),
                    const SizedBox(width: Gap.md),
                    if (widget.voice != null) SpeakButton(widget.voice!),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Gap.page,
                  Gap.md,
                  Gap.page,
                  Gap.lg,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(widget.title, style: t.headlineMedium),
                ),
              ),
              Expanded(
                child: widget.scroll
                    ? SingleChildScrollView(child: body)
                    : body,
              ),
              if (widget.button != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Gap.page,
                    Gap.sm,
                    Gap.page,
                    Gap.md,
                  ),
                  child: widget.button,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Grand pavé numérique (saisie du numéro, du code SMS, du code secret).
class BigNumPad extends StatelessWidget {
  const BigNumPad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    this.onSubmit,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) {
    Widget key(
      Widget child,
      VoidCallback? onTap, {
      String? label,
      bool accent = false,
    }) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Pressable(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap();
                },
          haptic: false,
          semanticLabel: label,
          child: Container(
            height: 62,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: accent && onTap != null
                  ? AppColors.brandGradient
                  : null,
              color: accent ? null : AppColors.surfaceHigh,
              borderRadius: Radii.lgAll,
            ),
            child: child,
          ),
        ),
      ),
    );
    final style = Theme.of(context).textTheme.headlineSmall;
    return Column(
      children: [
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(
            children: [
              for (final d in row)
                key(Text(d, style: style), () => onDigit(d), label: d),
            ],
          ),
        Row(
          children: [
            key(
              const Icon(Icons.backspace_outlined),
              onBackspace,
              label: 'Effacer',
            ),
            key(Text('0', style: style), () => onDigit('0'), label: '0'),
            key(
              const Icon(Icons.arrow_forward_rounded, color: Colors.white),
              onSubmit,
              label: 'Valider',
              accent: true,
            ),
          ],
        ),
      ],
    );
  }
}

/// Points du code (●●○○).
class CodeDots extends StatelessWidget {
  const CodeDots({
    super.key,
    required this.length,
    this.max = 4,
    this.error = false,
  });

  final int length;
  final int max;
  final bool error;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < max; i++)
          AnimatedContainer(
            duration: Motion.fast,
            margin: const EdgeInsets.symmetric(horizontal: 9),
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < length
                  ? (error ? AppColors.danger : AppColors.brandBright)
                  : Colors.transparent,
              border: Border.all(
                color: error ? AppColors.danger : AppColors.textTertiary,
                width: 2,
              ),
            ),
          ),
      ],
    );
  }
}
