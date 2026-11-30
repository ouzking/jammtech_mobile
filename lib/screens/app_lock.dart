import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/widgets/widgets.dart';
import '../services/local_security.dart';
import '../services/unlock_service.dart';
import 'disarm_keypad.dart';
import 'v1/forgot_secret.dart';

/// Écran de verrouillage (PIN local ou biométrie).
///
/// Le bouton SOS reste accessible sans déverrouiller : en danger, on ne doit
/// jamais avoir à saisir un code pour alerter.
class AppLockScreen extends StatefulWidget {
  const AppLockScreen({super.key, required this.onUnlocked, this.onSos});

  final VoidCallback onUnlocked;
  final VoidCallback? onSos;

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  final _sec = LocalSecurity.instance;
  int _failures = 0;
  bool _checking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (_sec.biometricsEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _biometric());
    }
  }

  Future<void> _biometric() async {
    if (await _sec.authenticate('Déverrouillez JammTech')) {
      widget.onUnlocked();
    }
  }

  /// Code secret ou code de détresse : même chemin, même résultat visible.
  Future<void> _check(String pin) async {
    if (_checking) return;
    setState(() => _checking = true);
    final r = await UnlockService.attempt(pin);
    if (!mounted) return;
    if (r.ok) {
      widget.onUnlocked();
      return;
    }
    HapticFeedback.heavyImpact();
    setState(() {
      _checking = false;
      _failures++;
      _error = r.message;
    });
  }

  Future<void> _forgot() async {
    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const ForgotSecretScreen()),
    );
    if (done == true && mounted) widget.onUnlocked();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: AppBackground(
          child: SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.all(Gap.md),
                    child: widget.onSos == null
                        ? const SizedBox.shrink()
                        : Pressable(
                            onTap: widget.onSos,
                            semanticLabel: 'SOS',
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                gradient: AppColors.dangerGradient,
                                borderRadius: BorderRadius.circular(100),
                              ),
                              child: const Text(
                                'SOS',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
                const Spacer(),
                const BrandMark(size: 64),
                const SizedBox(height: Gap.xl),
                if (_checking)
                  const Padding(
                    padding: EdgeInsets.all(Gap.xxl),
                    child: CircularProgressIndicator(),
                  )
                else
                  CodeKeypad(
                    title: 'JammTech est verrouillé',
                    subtitle: _failures == 0
                        ? 'Tapez votre code secret'
                        : (_error ?? 'Code incorrect'),
                    onSubmit: _check,
                  ),
                TextButton(
                  onPressed: _checking ? null : _forgot,
                  child: const Text('Code oublié ?'),
                ),
                if (_sec.biometricsEnabled)
                  TextButton.icon(
                    onPressed: _biometric,
                    icon: const Icon(Icons.fingerprint_rounded),
                    label: const Text('Utiliser la biométrie'),
                  ),
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
