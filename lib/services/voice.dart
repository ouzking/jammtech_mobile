import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../core/widgets/widgets.dart';

/// Guidage vocal : lit les écrans à voix haute, pour les personnes qui lisent
/// difficilement. Voix française du téléphone (le wolof demandera des
/// enregistrements audio, prévus dans une version suivante).
class Voice {
  Voice._();
  static final instance = Voice._();

  final _tts = FlutterTts();
  bool _ready = false;

  /// Lecture automatique à l'ouverture des étapes clés.
  final autoSpeak = ValueNotifier<bool>(true);

  Future<void> _init() async {
    if (_ready) return;
    try {
      await _tts.setLanguage('fr-FR');
      await _tts.setSpeechRate(0.45);
      await _tts.setPitch(1.0);
      _ready = true;
    } catch (e) {
      if (kDebugMode) debugPrint('Voix indisponible : $e');
    }
  }

  Future<void> say(String text) async {
    await _init();
    try {
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {}
  }

  /// Lit seulement si le guidage automatique est actif.
  Future<void> guide(String text) async {
    if (autoSpeak.value) await say(text);
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}

/// Bouton « écouter » : lit [text] à voix haute.
class SpeakButton extends StatelessWidget {
  const SpeakButton(this.text, {super.key, this.size = 48});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Écouter',
      child: Pressable(
        onTap: () => Voice.instance.say(text),
        semanticLabel: 'Écouter',
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.brand.withValues(alpha: 0.16),
            border: Border.all(color: AppColors.brand.withValues(alpha: 0.4)),
          ),
          child: Icon(
            Icons.volume_up_rounded,
            color: AppColors.brandBright,
            size: size * 0.5,
          ),
        ),
      ),
    );
  }
}
