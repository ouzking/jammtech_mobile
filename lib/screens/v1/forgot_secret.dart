import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/widgets/widgets.dart';
import '../../data/backend.dart';
import '../../data/repositories/account_repository.dart';
import '../../data/repositories/auth_repository.dart';
import '../../routes.dart';
import '../../services/local_security.dart';
import 'v1_widgets.dart';

enum _Step { intro, otp, code, confirm }

/// Code secret oublié : vérification par SMS, puis nouveau code.
/// Renvoie `true` (déverrouillé) une fois le nouveau code enregistré.
class ForgotSecretScreen extends StatefulWidget {
  const ForgotSecretScreen({super.key});

  @override
  State<ForgotSecretScreen> createState() => _ForgotSecretScreenState();
}

class _ForgotSecretScreenState extends State<ForgotSecretScreen> {
  _Step _step = _Step.intro;
  String _otp = '';
  String _code = '';
  String _first = '';
  bool _busy = false;
  bool _error = false;
  int _resendIn = 0;
  Timer? _timer;

  /// Numéro du compte (sans le +221).
  String get _phone {
    final raw = Backend.enabled
        ? (Backend.client.auth.currentUser?.phone ??
              AccountRepository.instance.dashboard.value?.phone ??
              '')
        : '771234567';
    final d = raw.replaceAll(RegExp(r'\D'), '');
    return d.startsWith('221') ? d.substring(3) : d;
  }

  String get _phoneDisplay {
    final d = _phone;
    if (d.length != 9) return d;
    return '${d.substring(0, 2)} ${d.substring(2, 5)} ${d.substring(5, 7)} ${d.substring(7)}';
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _fail(String m) {
    HapticFeedback.heavyImpact();
    setState(() {
      _busy = false;
      _error = true;
    });
    showAppSnack(
      context,
      m,
      icon: Icons.error_outline_rounded,
      color: AppColors.danger,
    );
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      await AuthRepository.instance.sendResetCode(_phone);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _otp = '';
        _step = _Step.otp;
        _resendIn = 30;
      });
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return t.cancel();
        setState(() => _resendIn--);
        if (_resendIn <= 0) t.cancel();
      });
    } on AppException catch (e) {
      if (mounted) _fail(e.message);
    }
  }

  Future<void> _verify() async {
    setState(() => _busy = true);
    try {
      await AuthRepository.instance.verifyOtp(_phone, _otp);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = false;
        _step = _Step.code;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _otp = '');
      _fail(e.message);
    }
  }

  Future<void> _save() async {
    if (_code != _first) {
      setState(() {
        _code = '';
        _first = '';
        _step = _Step.code;
      });
      _fail('Les deux codes sont différents. Recommencez.');
      return;
    }
    setState(() => _busy = true);
    try {
      if (Backend.enabled) {
        await Backend.rpc<dynamic>('reset_secret_code_after_otp', {
          'p_new_code': _code,
        });
      }
      await LocalSecurity.instance.setPin(_code);
      // Le serveur efface le code de détresse lors d'une réinitialisation.
      await LocalSecurity.instance.setDuress(null);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.check_circle_rounded, size: 48),
          title: const Text('Nouveau code enregistré'),
          content: const Text(
            'Par sécurité, votre code de détresse a été effacé. '
            'Pensez à le redéfinir.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Plus tard'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pushNamed(context, AppRoutes.securityCodes);
              },
              child: const Text('Le redéfinir'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _code = '';
        _first = '';
        _step = _Step.code;
      });
      _fail(e.message);
    } catch (e) {
      if (mounted) _fail(toAppException(e).message);
    }
  }

  void _digit(String d) {
    setState(() {
      _error = false;
      if (_step == _Step.otp && _otp.length < 6) _otp += d;
      if ((_step == _Step.code || _step == _Step.confirm) && _code.length < 4) {
        _code += d;
      }
    });
    if (_step == _Step.otp && _otp.length == 6) _verify();
    if (_step == _Step.code && _code.length == 4) {
      setState(() {
        _first = _code;
        _code = '';
        _step = _Step.confirm;
      });
    } else if (_step == _Step.confirm && _code.length == 4) {
      _save();
    }
  }

  void _backspace() {
    String cut(String s) => s.isEmpty ? s : s.substring(0, s.length - 1);
    setState(() {
      if (_step == _Step.otp) _otp = cut(_otp);
      if (_step == _Step.code || _step == _Step.confirm) _code = cut(_code);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final (title, voice) = switch (_step) {
      _Step.intro => (
        'Code oublié ?',
        'Nous allons vous envoyer un code par SMS pour vérifier que c’est bien vous.',
      ),
      _Step.otp => (
        'Code reçu par SMS',
        'Tapez le code à six chiffres reçu par SMS.',
      ),
      _Step.code => (
        'Nouveau code secret',
        'Choisissez un nouveau code de quatre chiffres.',
      ),
      _Step.confirm => (
        'Confirmez le code',
        'Tapez le même code une deuxième fois.',
      ),
    };

    return StepPage(
      title: title,
      voice: voice,
      step: _step.index + 1,
      steps: _Step.values.length,
      scroll: false,
      button: _step == _Step.intro
          ? AppButton(
              label: 'Recevoir un code par SMS',
              icon: Icons.sms_rounded,
              loading: _busy,
              onPressed: _send,
            )
          : null,
      child: _step == _Step.intro
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Un code sera envoyé au +221 $_phoneDisplay.',
                  style: t.titleMedium,
                ),
                const SizedBox(height: Gap.md),
                Text(
                  'Votre code de détresse sera effacé : vous pourrez le redéfinir ensuite.',
                  style: t.bodyMedium?.copyWith(color: AppColors.textSecondary),
                ),
              ],
            )
          : Column(
              children: [
                const Spacer(),
                SizedBox(
                  height: 56,
                  child: Center(
                    child: _busy
                        ? const CircularProgressIndicator()
                        : CodeDots(
                            length: _step == _Step.otp
                                ? _otp.length
                                : _code.length,
                            max: _step == _Step.otp ? 6 : 4,
                            error: _error,
                          ),
                  ),
                ),
                if (_step == _Step.otp)
                  _resendIn > 0
                      ? Text(
                          'Nouveau code dans ${_resendIn}s',
                          style: t.bodySmall?.copyWith(
                            color: AppColors.textTertiary,
                          ),
                        )
                      : TextButton(
                          onPressed: _send,
                          child: const Text('Renvoyer le code'),
                        ),
                const Spacer(),
                BigNumPad(
                  onDigit: _busy ? (_) {} : _digit,
                  onBackspace: _backspace,
                ),
                const SizedBox(height: Gap.md),
              ],
            ),
    );
  }
}
