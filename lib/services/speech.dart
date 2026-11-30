import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Dictée vocale : la personne dit un lieu au lieu de l'écrire.
/// Reconnaissance du téléphone, en français.
class Speech {
  Speech._();
  static final instance = Speech._();

  final _stt = SpeechToText();
  bool? _available;

  /// `true` pendant l'écoute (pour animer le micro).
  final listening = ValueNotifier<bool>(false);

  Future<bool> get available async {
    if (_available != null) return _available!;
    try {
      _available = await _stt.initialize(
        onStatus: (s) => listening.value = s == SpeechToText.listeningStatus,
        onError: (_) => listening.value = false,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('Dictée indisponible : $e');
      _available = false;
    }
    return _available!;
  }

  /// Écoute une phrase et renvoie le texte reconnu (`null` si rien).
  /// [onPartial] reçoit le texte au fur et à mesure.
  Future<String?> listenOnce({ValueChanged<String>? onPartial}) async {
    if (!await available) return null;
    final done = Completer<String?>();
    String last = '';
    // Options encore acceptées par speech_to_text 7.x (migration vers
    // SpeechListenOptions à faire lors d'une montée de version).
    // ignore_for_file: deprecated_member_use
    await _stt.listen(
      localeId: 'fr_FR',
      listenFor: const Duration(seconds: 12),
      pauseFor: const Duration(seconds: 3),
      onResult: (r) {
        last = r.recognizedWords;
        onPartial?.call(last);
        if (r.finalResult && !done.isCompleted) {
          done.complete(last.isEmpty ? null : last);
        }
      },
    );
    // Fin d'écoute sans résultat final (silence, délai…).
    void onStop() {
      if (!listening.value && !done.isCompleted) {
        done.complete(last.isEmpty ? null : last);
      }
    }

    listening.addListener(onStop);
    final text = await done.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () => last.isEmpty ? null : last,
    );
    listening.removeListener(onStop);
    return text;
  }

  Future<void> stop() async {
    try {
      await _stt.stop();
    } catch (_) {}
  }
}
