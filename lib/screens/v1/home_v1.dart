import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../data/repositories/account_repository.dart';
import '../../data/repositories/transport_repository.dart';
import '../../routes.dart';
import '../../services/session.dart';
import '../../services/voice.dart';
import '../emergency_sheets.dart';
import '../home.dart' show UserAvatar;
import 'v1_widgets.dart';

/// Écran principal de la V1 (Transport sécurisé), pensé comme Wave :
/// un état clair en haut, quatre gros boutons, la liste des trajets en dessous.
class HomeV1Screen extends StatefulWidget {
  const HomeV1Screen({super.key});

  @override
  State<HomeV1Screen> createState() => _HomeV1ScreenState();
}

class _HomeV1ScreenState extends State<HomeV1Screen> {
  final _transport = TransportRepository.instance;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _refresh();
    // Compte à rebours et état serveur (« Tout va bien ? » même sans push).
    _tick = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted) return;
      setState(() {});
      final s = _transport.summary.value;
      if (s?.activeTrip != null || (s?.watched.isNotEmpty ?? false)) {
        _transport
            .refresh()
            .then((s) => _maybeAskCheckin(s.activeTrip))
            .ignore();
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  bool _checkinShown = false;

  void _maybeAskCheckin(Trip? t) {
    if (t == null || !t.checkinPending) {
      _checkinShown = false;
      return;
    }
    if (_checkinShown || !mounted) return;
    _checkinShown = true;
    Navigator.pushNamed(context, AppRoutes.tripCheckin);
  }

  Future<void> _refresh() async {
    try {
      if (Backend.enabled) await Session.refreshAll();
      final s = await _transport.refresh();
      _maybeAskCheckin(s.activeTrip);
    } catch (e) {
      if (mounted) {
        showAppSnack(
          context,
          toAppException(e).message,
          icon: Icons.wifi_off_rounded,
          color: AppColors.warning,
        );
      }
    }
  }

  Future<void> _arrive(Trip t) async {
    HapticFeedback.heavyImpact();
    try {
      await _transport.arrive(t.id);
      Voice.instance.guide('Bien arrivé. Vos proches sont prévenus.');
      if (mounted) _celebrate();
    } on AppException catch (e) {
      if (mounted) {
        showAppSnack(
          context,
          e.message,
          icon: Icons.error_outline_rounded,
          color: AppColors.danger,
        );
      }
    }
  }

  void _celebrate() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Container(
          width: 84,
          height: 84,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppColors.successGradient,
          ),
          child: const Icon(Icons.check_rounded, color: Colors.white, size: 52),
        ),
        title: const Text('Bien arrivé·e !', textAlign: TextAlign.center),
        content: const Text(
          'Vos proches sont prévenus.',
          textAlign: TextAlign.center,
        ),
        actions: [
          AppButton(label: 'OK', onPressed: () => Navigator.pop(context)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: ValueListenableBuilder(
            valueListenable: AccountRepository.instance.dashboard,
            builder: (context, d, _) => ValueListenableBuilder(
              valueListenable: _transport.summary,
              builder: (context, s, _) {
                final active = s?.activeTrip;
                return RefreshIndicator(
                  onRefresh: _refresh,
                  color: AppColors.brandBright,
                  backgroundColor: AppColors.surfaceHigh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      Gap.page,
                      Gap.sm,
                      Gap.page,
                      Gap.xxl,
                    ),
                    children: [
                      // En-tête
                      Row(
                        children: [
                          Pressable(
                            onTap: () =>
                                Navigator.pushNamed(context, AppRoutes.profile),
                            semanticLabel: 'Mon profil',
                            child: UserAvatar(dashboard: d, size: 46),
                          ),
                          const SizedBox(width: Gap.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${greeting()},',
                                  style: t.bodyMedium?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                Text(
                                  d?.firstName.isNotEmpty == true
                                      ? d!.firstName
                                      : 'JammTech',
                                  style: t.titleLarge,
                                ),
                              ],
                            ),
                          ),
                          SpeakButton(
                            active == null
                                ? 'Pour partir en sécurité, appuyez sur le bouton bleu Trajet. '
                                      'En danger, appuyez sur le bouton rouge SOS.'
                                : 'Trajet en cours vers ${active.destinationLabel}. '
                                      'Quand vous êtes arrivé, appuyez sur le bouton vert.',
                            size: 44,
                          ),
                        ],
                      ),
                      const SizedBox(height: Gap.xl),

                      // État
                      active == null
                          ? _SafeCard(
                              onStart: () => Navigator.pushNamed(
                                context,
                                AppRoutes.startTrip,
                              ),
                            )
                          : _TripCard(
                              trip: active,
                              onArrive: () => _arrive(active),
                              onOpen: () => Navigator.pushNamed(
                                context,
                                AppRoutes.transport,
                              ),
                              onCheckin: () => Navigator.pushNamed(
                                context,
                                AppRoutes.tripCheckin,
                              ),
                            ),
                      const SizedBox(height: Gap.xl),

                      // Gros boutons
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: BigAction(
                              icon: Icons.route_rounded,
                              label: 'Trajet',
                              color: AppColors.brand,
                              speak:
                                  'Trajet : vos proches suivent votre voyage',
                              onTap: () => Navigator.pushNamed(
                                context,
                                active == null
                                    ? AppRoutes.startTrip
                                    : AppRoutes.transport,
                              ),
                            ),
                          ),
                          Expanded(
                            child: BigAction(
                              icon: Icons.sos_rounded,
                              label: 'SOS',
                              color: AppColors.danger,
                              speak: 'SOS : alerter vos proches tout de suite',
                              onTap: () =>
                                  Navigator.pushNamed(context, AppRoutes.sos),
                            ),
                          ),
                          Expanded(
                            child: BigAction(
                              icon: Icons.groups_rounded,
                              label: 'Proches',
                              color: AppColors.success,
                              speak:
                                  'Proches : les personnes qui veillent sur vous',
                              onTap: () => Navigator.pushNamed(
                                context,
                                AppRoutes.contacts,
                              ),
                            ),
                          ),
                          Expanded(
                            child: BigAction(
                              icon: Icons.call_rounded,
                              label: 'Urgences',
                              color: AppColors.warning,
                              speak:
                                  'Urgences : appeler la police, les pompiers ou le SAMU',
                              onTap: () => showEmergencyNumbersSheet(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Gap.xl),

                      // Proches en route
                      if (s != null && s.watched.isNotEmpty) ...[
                        const SectionHeader('Mes proches en route'),
                        for (final w in s.watched) ...[
                          _WatchedRow(trip: w),
                          const SizedBox(height: Gap.sm),
                        ],
                        const SizedBox(height: Gap.lg),
                      ],

                      // Historique
                      SectionHeader(
                        'Mes trajets',
                        action: (d?.protectedPeopleCount ?? 0) > 0
                            ? 'Je protège'
                            : null,
                        onAction: () => Navigator.pushNamed(
                          context,
                          AppRoutes.protectedPeople,
                        ),
                      ),
                      if (s == null || s.recent.isEmpty)
                        AppCard(
                          child: Row(
                            children: [
                              const IconBadge(
                                icon: Icons.history_rounded,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: Gap.md),
                              Expanded(
                                child: Text(
                                  'Vos trajets apparaîtront ici.',
                                  style: t.bodyMedium?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        SettingsGroup(
                          children: [
                            for (final r in s.recent.take(8))
                              _HistoryRow(trip: r),
                          ],
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Aucun trajet : message rassurant + grand bouton.
class _SafeCard extends StatelessWidget {
  const _SafeCard({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(Gap.lg),
      radius: Radii.xlAll,
      glow: AppColors.brand,
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF2B63FF), Color(0xFF1641C4), Color(0xFF0E1E5C)],
      ),
      borderColor: Colors.white.withValues(alpha: 0.12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const StatusPill(label: 'Protection prête'),
          const SizedBox(height: Gap.md),
          Text(
            'Vous partez ?',
            style: t.headlineMedium?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            'Vos proches suivront votre trajet jusqu’à l’arrivée.',
            style: t.bodyLarge?.copyWith(
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: Gap.lg),
          Pressable(
            onTap: onStart,
            semanticLabel: 'Démarrer un trajet',
            child: Container(
              height: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: Radii.lgAll,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.play_circle_fill_rounded,
                    color: AppColors.brandDeep,
                    size: 28,
                  ),
                  const SizedBox(width: Gap.xs),
                  Flexible(
                    child: Text(
                      'Démarrer un trajet',
                      overflow: TextOverflow.ellipsis,
                      style: t.titleMedium?.copyWith(
                        color: AppColors.brandDeep,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Trajet en cours : compte à rebours géant + bouton vert « Arrivé ».
class _TripCard extends StatelessWidget {
  const _TripCard({
    required this.trip,
    required this.onArrive,
    required this.onOpen,
    required this.onCheckin,
  });

  final Trip trip;
  final VoidCallback onArrive;
  final VoidCallback onOpen;
  final VoidCallback onCheckin;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final late = trip.remaining.isNegative;
    final minutes = trip.remaining.inMinutes.abs();
    final color = trip.checkinPending
        ? AppColors.danger
        : late
        ? AppColors.warning
        : AppColors.success;

    return Column(
      children: [
        if (trip.checkinPending) ...[
          AppCard(
            onTap: onCheckin,
            gradient: AppColors.dangerGradient,
            glow: AppColors.danger,
            borderColor: Colors.white.withValues(alpha: 0.2),
            child: Row(
              children: [
                const Icon(Icons.help_rounded, color: Colors.white, size: 36),
                const SizedBox(width: Gap.md),
                Expanded(
                  child: Text(
                    'Tout va bien ?\nTouchez ici pour répondre',
                    style: t.titleMedium?.copyWith(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Gap.md),
        ],
        AppCard(
          onTap: onOpen,
          padding: const EdgeInsets.all(Gap.lg),
          radius: Radii.xlAll,
          glow: color,
          borderColor: color.withValues(alpha: 0.4),
          child: Column(
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 104,
                    height: 104,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: trip.progress,
                          strokeWidth: 9,
                          strokeCap: StrokeCap.round,
                          color: color,
                          backgroundColor: AppColors.surfaceHighest,
                        ),
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(trip.mode.icon, color: color, size: 22),
                              Text(
                                late ? '+$minutes' : '$minutes',
                                style: t.headlineMedium,
                              ),
                              Text(
                                'min',
                                style: t.labelSmall?.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: Gap.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StatusPill(
                          label: late ? 'En retard' : 'En route',
                          color: color,
                        ),
                        const SizedBox(height: Gap.xs),
                        Text(
                          trip.destinationLabel,
                          style: t.titleLarge,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Arrivée vers ${clock(trip.expectedArrival)}',
                          style: t.bodyMedium?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Gap.lg),
              Pressable(
                onTap: onArrive,
                semanticLabel: 'Je suis arrivé',
                child: Container(
                  height: 64,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: AppColors.successGradient,
                    borderRadius: Radii.lgAll,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.success.withValues(alpha: 0.35),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                        spreadRadius: -6,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.where_to_vote_rounded,
                        color: Color(0xFF053B2A),
                        size: 30,
                      ),
                      const SizedBox(width: Gap.xs),
                      Text(
                        'Je suis arrivé·e',
                        style: t.titleLarge?.copyWith(
                          color: const Color(0xFF053B2A),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WatchedRow extends StatelessWidget {
  const _WatchedRow({required this.trip});

  final WatchedTrip trip;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final alert = trip.status == TripStatus.escalated;
    return AppCard(
      onTap: () => Navigator.pushNamed(
        context,
        AppRoutes.watchTrip,
        arguments: trip.tripId,
      ),
      gradient: alert ? AppColors.dangerGradient : null,
      child: Row(
        children: [
          IconBadge(
            icon: trip.mode.icon,
            color: alert ? Colors.white : AppColors.success,
          ),
          const SizedBox(width: Gap.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(trip.travelerName, style: t.titleSmall),
                Text(
                  alert
                      ? 'Alerte ! Touchez pour voir'
                      : 'Vers ${trip.destinationLabel} · ${clock(trip.expectedArrival)}',
                  style: t.bodySmall?.copyWith(
                    color: alert ? Colors.white : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final (color, icon, label) = switch (trip.status) {
      TripStatus.arrived => (
        AppColors.success,
        Icons.check_circle_rounded,
        'Arrivé',
      ),
      TripStatus.cancelled => (
        AppColors.textSecondary,
        Icons.cancel_rounded,
        'Annulé',
      ),
      TripStatus.escalated => (AppColors.danger, Icons.sos_rounded, 'Alerte'),
      TripStatus.expired => (
        AppColors.warning,
        Icons.timer_off_rounded,
        'Expiré',
      ),
      TripStatus.active => (AppColors.brand, Icons.route_rounded, 'En cours'),
    };
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: 12),
      child: Row(
        children: [
          IconBadge(icon: trip.mode.icon, color: color, size: 40),
          const SizedBox(width: Gap.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  trip.destinationLabel,
                  style: t.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${dayLabel(trip.startedAt)} · ${clock(trip.startedAt)}',
                  style: t.bodySmall?.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 4),
          Text(label, style: t.labelMedium?.copyWith(color: color)),
        ],
      ),
    );
  }
}
