import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/utils/validators.dart';
import '../../core/widgets/widgets.dart';
import '../../data/backend.dart';
import '../../data/repositories/account_repository.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/home_repository.dart';
import '../../routes.dart';
import '../../services/local_security.dart';
import '../../services/session.dart';
import 'v1_widgets.dart';

enum _Step { phone, otp, name, secret, confirm }

/// Connexion façon Wave : numéro → code SMS → prénom (nouveau compte) →
/// code secret à 4 chiffres. Aucun mot de passe à écrire.
class PhoneLoginScreen extends StatefulWidget {
  const PhoneLoginScreen({super.key});

  @override
  State<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends State<PhoneLoginScreen> {
  static const _otpLength = 6;
  static const _codeLength = 4;

  _Step _step = _Step.phone;
  String _phone = '';
  String _otp = '';
  String _code = '';
  String _firstCode = '';
  bool _hasServerCode = false;
  bool _busy = false;
  bool _error = false;
  int _resendIn = 0;
  Timer? _timer;
  final _name = TextEditingController();

  @override
  void dispose() {
    _timer?.cancel();
    _name.dispose();
    super.dispose();
  }

  String get _phoneDisplay {
    final d = _phone;
    final parts = <String>[];
    if (d.isNotEmpty) parts.add(d.substring(0, d.length.clamp(0, 2)));
    if (d.length > 2) parts.add(d.substring(2, d.length.clamp(2, 5)));
    if (d.length > 5) parts.add(d.substring(5, d.length.clamp(5, 7)));
    if (d.length > 7) parts.add(d.substring(7));
    return parts.join(' ');
  }

  void _fail(String message) {
    HapticFeedback.heavyImpact();
    setState(() {
      _busy = false;
      _error = true;
    });
    showAppSnack(
      context,
      message,
      icon: Icons.error_outline_rounded,
      color: AppColors.danger,
    );
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _resendIn = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _resendIn--);
      if (_resendIn <= 0) t.cancel();
    });
  }

  // --- Étapes ---------------------------------------------------------------

  Future<void> _sendCode() async {
    if (Validators.phone(_phone) != null) {
      _fail('Numéro incomplet : 9 chiffres, par exemple 77 123 45 67.');
      return;
    }
    setState(() => _busy = true);
    try {
      await AuthRepository.instance.sendLoginCode(_phone);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = false;
        _otp = '';
        _step = _Step.otp;
      });
      _startTimer();
    } on AppException catch (e) {
      if (mounted) _fail(e.message);
    }
  }

  Future<void> _verifyOtp() async {
    setState(() => _busy = true);
    try {
      await AuthRepository.instance.verifyOtp(_phone, _otp);
      final d = await AccountRepository.instance.refreshDashboard();
      final codes = await HomeRepository.instance.securityCodesStatus();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = false;
        _hasServerCode = codes.hasDisarm;
        _step = d.fullName.trim().isEmpty && Backend.enabled
            ? _Step.name
            : _Step.secret;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _otp = '');
      _fail(e.message);
    }
  }

  Future<void> _saveName() async {
    if (_name.text.trim().length < 2) {
      _fail('Écrivez votre prénom.');
      return;
    }
    setState(() => _busy = true);
    try {
      await AccountRepository.instance.setFullName(_name.text);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _step = _Step.secret;
      });
    } on AppException catch (e) {
      if (mounted) _fail(e.message);
    }
  }

  Future<void> _onCodeComplete() async {
    if (!_hasServerCode && _step == _Step.secret) {
      // Nouveau code : on demande de le confirmer.
      setState(() {
        _firstCode = _code;
        _code = '';
        _step = _Step.confirm;
      });
      return;
    }
    if (_step == _Step.confirm && _code != _firstCode) {
      setState(() {
        _code = '';
        _firstCode = '';
        _step = _Step.secret;
      });
      _fail('Les deux codes sont différents. Recommencez.');
      return;
    }
    setState(() => _busy = true);
    try {
      // Crée le code, ou vérifie celui déjà enregistré sur le serveur.
      await HomeRepository.instance.setupSecretCode(_code);
      await LocalSecurity.instance.setPin(_code);
      Session.onSignedIn().ignore();
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.home, (_) => false);
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _code = '');
      _fail(
        e.code == 'invalid_code' || e.code == '28P01' || e.status == 401
            ? 'Code secret incorrect.'
            : e.message,
      );
    }
  }

  void _digit(String d) {
    setState(() {
      _error = false;
      switch (_step) {
        case _Step.phone:
          if (_phone.length < 9) _phone += d;
        case _Step.otp:
          if (_otp.length < _otpLength) _otp += d;
        case _Step.secret:
        case _Step.confirm:
          if (_code.length < _codeLength) _code += d;
        case _Step.name:
      }
    });
    if (_step == _Step.otp && _otp.length == _otpLength) _verifyOtp();
    if ((_step == _Step.secret || _step == _Step.confirm) &&
        _code.length == _codeLength) {
      _onCodeComplete();
    }
  }

  void _backspace() {
    String cut(String s) => s.isEmpty ? s : s.substring(0, s.length - 1);
    setState(() {
      _error = false;
      switch (_step) {
        case _Step.phone:
          _phone = cut(_phone);
        case _Step.otp:
          _otp = cut(_otp);
        case _Step.secret:
        case _Step.confirm:
          _code = cut(_code);
        case _Step.name:
      }
    });
  }

  void _back() {
    setState(() {
      _error = false;
      _step = switch (_step) {
        _Step.phone => _Step.phone,
        _Step.otp => _Step.phone,
        _Step.name => _Step.otp,
        _Step.secret => _Step.secret,
        _Step.confirm => _Step.secret,
      };
      _code = '';
    });
    if (_step == _Step.phone && !Navigator.canPop(context)) return;
  }

  // --- Interface -------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final (title, voice) = switch (_step) {
      _Step.phone => ('Votre numéro', 'Tapez votre numéro de téléphone.'),
      _Step.otp => (
        'Code reçu par SMS',
        'Tapez le code à six chiffres reçu par SMS.',
      ),
      _Step.name => ('Votre prénom', 'Écrivez votre prénom.'),
      _Step.secret =>
        _hasServerCode
            ? (
                'Votre code secret',
                'Tapez votre code secret à quatre chiffres.',
              )
            : (
                'Créez votre code secret',
                'Choisissez un code secret de quatre chiffres. Ne le donnez à personne.',
              ),
      _Step.confirm => (
        'Confirmez le code',
        'Tapez le même code une deuxième fois.',
      ),
    };

    return PopScope(
      canPop: _step == _Step.phone,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: StepPage(
        title: title,
        voice: voice,
        step: _step.index + 1,
        steps: _Step.values.length,
        scroll: _step == _Step.name,
        onBack: _step == _Step.phone ? null : _back,
        button: _step == _Step.name
            ? AppButton(
                label: 'Continuer',
                loading: _busy,
                onPressed: _saveName,
              )
            : null,
        child: switch (_step) {
          _Step.name => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _name,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                style: t.headlineSmall,
                decoration: const InputDecoration(
                  hintText: 'Ex. Awa',
                  prefixIcon: Icon(Icons.person_rounded),
                ),
                onSubmitted: (_) => _saveName(),
              ),
              const SizedBox(height: Gap.md),
              Text(
                'Vos proches verront ce prénom quand vous les alertez.',
                style: t.bodyMedium?.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),
          _ => Column(
            children: [
              const Spacer(),
              if (_busy)
                const SizedBox(
                  height: 56,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_step == _Step.phone)
                _PhoneDisplay(text: _phoneDisplay, error: _error)
              else
                SizedBox(
                  height: 56,
                  child: Center(
                    child: CodeDots(
                      length: _step == _Step.otp ? _otp.length : _code.length,
                      max: _step == _Step.otp ? _otpLength : _codeLength,
                      error: _error,
                    ),
                  ),
                ),
              const SizedBox(height: Gap.sm),
              if (_step == _Step.otp)
                _resendIn > 0
                    ? Text(
                        'Envoyé au +221 $_phoneDisplay · nouveau code dans ${_resendIn}s',
                        textAlign: TextAlign.center,
                        style: t.bodySmall?.copyWith(
                          color: AppColors.textTertiary,
                        ),
                      )
                    : TextButton.icon(
                        onPressed: _sendCode,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Renvoyer le code'),
                      ),
              if (_step == _Step.secret || _step == _Step.confirm)
                Text(
                  'Ce code ouvre l’application et confirme que tout va bien.',
                  textAlign: TextAlign.center,
                  style: t.bodySmall?.copyWith(color: AppColors.textSecondary),
                ),
              const Spacer(),
              BigNumPad(
                onDigit: _busy ? (_) {} : _digit,
                onBackspace: _backspace,
                onSubmit: _step == _Step.phone && _phone.length == 9 && !_busy
                    ? _sendCode
                    : null,
              ),
              const SizedBox(height: Gap.md),
            ],
          ),
        },
      ),
    );
  }
}

class _PhoneDisplay extends StatelessWidget {
  const _PhoneDisplay({required this.text, required this.error});

  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh,
        borderRadius: Radii.lgAll,
        border: Border.all(
          color: error ? AppColors.danger : AppColors.border,
          width: error ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          const Text('🇸🇳', style: TextStyle(fontSize: 26)),
          const SizedBox(width: Gap.sm),
          Text(
            '+221',
            style: t.headlineSmall?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(width: Gap.sm),
          Expanded(
            child: Text(
              text.isEmpty ? '77 000 00 00' : text,
              style: t.headlineSmall?.copyWith(
                color: text.isEmpty
                    ? AppColors.textTertiary
                    : AppColors.textPrimary,
                letterSpacing: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
