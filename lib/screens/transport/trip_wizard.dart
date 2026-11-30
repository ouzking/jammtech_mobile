import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/jamm_map.dart';
import '../../core/widgets/widgets.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../data/repositories/contacts_repository.dart';
import '../../data/repositories/transport_repository.dart';
import '../../routes.dart';
import '../../services/location_service.dart';
import '../../services/geocoding.dart';
import '../../services/places.dart';
import '../../services/speech.dart';
import '../../services/voice.dart';
import '../emergency_sheets.dart' show ContactAvatar;
import '../v1/v1_widgets.dart';

enum _WStep { mode, place, time, vehicle, confirm }

/// Démarrer un trajet, une question par écran, sans rien avoir à écrire.
class TripWizardScreen extends StatefulWidget {
  const TripWizardScreen({super.key});

  @override
  State<TripWizardScreen> createState() => _TripWizardScreenState();
}

class _TripWizardScreenState extends State<TripWizardScreen> {
  static const _durations = [15, 30, 45, 60, 90, 120];

  _WStep _step = _WStep.mode;
  TripMode? _mode;
  SavedPlace? _place;
  int? _minutes;
  Uint8List? _photo;
  final _plate = TextEditingController();
  bool _starting = false;

  List<_WStep> get _steps => [
    _WStep.mode,
    _WStep.place,
    _WStep.time,
    if (_mode?.hasDriver ?? true) _WStep.vehicle,
    _WStep.confirm,
  ];

  bool get _night {
    final h = DateTime.now().hour;
    return h >= 21 || h < 6;
  }

  @override
  void initState() {
    super.initState();
    Places.instance.load();
    if (ContactsRepository.instance.contacts.value.isEmpty) {
      ContactsRepository.instance.refresh().ignore();
    }
  }

  @override
  void dispose() {
    _plate.dispose();
    super.dispose();
  }

  void _next() {
    final i = _steps.indexOf(_step);
    if (i < _steps.length - 1) setState(() => _step = _steps[i + 1]);
  }

  void _back() {
    final i = _steps.indexOf(_step);
    if (i == 0) {
      Navigator.maybePop(context);
    } else {
      setState(() => _step = _steps[i - 1]);
    }
  }

  // --- Lieux ------------------------------------------------------------------

  Future<void> _choosePreset(String key, String label) async {
    final saved = Places.instance.byKey(key);
    if (saved != null) {
      setState(() => _place = saved);
      _next();
      return;
    }
    final picked = await _pickOnMap(
      title: 'Où est « $label » ?',
      voice:
          'Où se trouve $label ? Écrivez le lieu, ou appuyez sur le micro et dites-le. '
          'Vous pouvez aussi déplacer la carte. Puis appuyez sur C’est ici.',
    );
    if (picked == null) return;
    final place = SavedPlace(
      key,
      label,
      picked.point.latitude,
      picked.point.longitude,
    );
    await Places.instance.save(place);
    if (!mounted) return;
    setState(() => _place = place);
    _next();
  }

  Future<void> _chooseOther() async {
    final picked = await _pickOnMap(
      title: 'Où allez-vous ?',
      voice:
          'Où allez-vous ? Écrivez le lieu, ou appuyez sur le micro et dites-le. '
          'Vous pouvez aussi déplacer la carte. Puis appuyez sur C’est ici.',
    );
    if (picked == null || !mounted) return;
    setState(
      () => _place = SavedPlace(
        'other',
        picked.label ?? 'Destination',
        picked.point.latitude,
        picked.point.longitude,
      ),
    );
    _next();
  }

  Future<PickedPlace?> _pickOnMap({
    required String title,
    required String voice,
  }) {
    return Navigator.push<PickedPlace>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _MapPicker(title: title, voice: voice),
      ),
    );
  }

  // --- Véhicule ---------------------------------------------------------------

  Future<void> _takePhoto() async {
    try {
      final x = await ImagePicker().pickImage(
        source: ImageSource.camera,
        maxWidth: 1000,
        imageQuality: 70,
      );
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (mounted) setState(() => _photo = bytes);
    } catch (_) {
      if (mounted) {
        showAppSnack(
          context,
          'Appareil photo indisponible.',
          icon: Icons.error_outline_rounded,
          color: AppColors.danger,
        );
      }
    }
  }

  // --- Démarrage ----------------------------------------------------------------

  Future<void> _start() async {
    final mode = _mode, place = _place, minutes = _minutes;
    if (mode == null || place == null || minutes == null) return;
    setState(() => _starting = true);
    final p = await LocationService.instance
        .currentPosition()
        .timeout(const Duration(seconds: 3), onTimeout: () => null)
        .catchError((_) => null);
    try {
      final contacts = ContactsRepository.instance.contacts.value;
      final trip = await TransportRepository.instance.start(
        mode: mode,
        destinationLabel: place.label,
        destLat: place.lat,
        destLng: place.lng,
        expectedArrival: DateTime.now().add(Duration(minutes: minutes)),
        watcherIds: contacts.isEmpty ? null : [for (final c in contacts) c.id],
        plate: _plate.text.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), ''),
        lat: p?.latitude,
        lng: p?.longitude,
        accuracy: p?.accuracy,
        night: _night,
      );
      if (_photo != null) {
        TransportRepository.instance
            .attachVehiclePhoto(trip.id, _photo!)
            .ignore();
      }
      HapticFeedback.heavyImpact();
      Voice.instance.guide(
        'C’est parti. Vos proches suivent votre trajet. Bon voyage.',
      );
      if (!mounted) return;
      Navigator.pop(context);
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _starting = false);
      showAppSnack(
        context,
        e.message,
        icon: Icons.error_outline_rounded,
        color: AppColors.danger,
      );
    }
  }

  // --- Interface ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final steps = _steps;
    final index = steps.indexOf(_step) + 1;
    return PopScope(
      canPop: _step == _WStep.mode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: switch (_step) {
        _WStep.mode => StepPage(
          key: const ValueKey('mode'),
          title: 'Comment voyagez-vous ?',
          voice:
              'Comment voyagez-vous ? Taxi, clando, moto, bus, à pied ou voiture.',
          step: index,
          steps: steps.length,
          onBack: _back,
          child: _grid([
            for (final m in TripMode.values)
              ChoiceTile(
                icon: m.icon,
                label: m.label,
                selected: _mode == m,
                onTap: () {
                  setState(() => _mode = m);
                  Future.delayed(Motion.medium, _next);
                },
              ),
          ]),
        ),
        _WStep.place => ValueListenableBuilder(
          key: const ValueKey('place'),
          valueListenable: Places.instance.places,
          builder: (context, _, _) => StepPage(
            title: 'Où allez-vous ?',
            voice:
                'Où allez-vous ? Choisissez Maison, Travail, École, Marché, ou Autre endroit.',
            step: index,
            steps: steps.length,
            onBack: _back,
            child: _grid([
              for (final (key, label) in Places.presets)
                () {
                  final saved = Places.instance.byKey(key);
                  return ChoiceTile(
                    icon: SavedPlace(key, label, 0, 0).icon,
                    label: label,
                    caption: saved == null ? 'Toucher pour placer' : null,
                    color: AppColors.success,
                    selected: _place?.key == key,
                    onTap: () => _choosePreset(key, label),
                  );
                }(),
              ChoiceTile(
                icon: Icons.add_location_alt_rounded,
                label: 'Autre endroit',
                color: AppColors.success,
                selected: _place?.key == 'other',
                onTap: _chooseOther,
              ),
            ]),
          ),
        ),
        _WStep.time => StepPage(
          key: const ValueKey('time'),
          title: 'Combien de temps ?',
          voice: 'Combien de temps dure votre trajet ? Choisissez une durée.',
          step: index,
          steps: steps.length,
          onBack: _back,
          child: _grid([
            for (final m in _durations)
              ChoiceTile(
                icon: Icons.schedule_rounded,
                label: m < 60
                    ? '$m min'
                    : (m % 60 == 0 ? '${m ~/ 60} h' : '${m ~/ 60} h ${m % 60}'),
                caption:
                    'Arrivée ${clock(DateTime.now().add(Duration(minutes: m)))}',
                color: AppColors.warning,
                selected: _minutes == m,
                onTap: () {
                  setState(() => _minutes = m);
                  Future.delayed(Motion.medium, _next);
                },
              ),
          ]),
        ),
        _WStep.vehicle => StepPage(
          key: const ValueKey('vehicle'),
          title: 'Photo du véhicule',
          voice:
              'Prenez en photo la plaque du véhicule. C’est conseillé, mais vous pouvez passer.',
          step: index,
          steps: steps.length,
          onBack: _back,
          button: AppButton(
            label: _photo == null && _plate.text.isEmpty
                ? 'Passer'
                : 'Continuer',
            icon: Icons.arrow_forward_rounded,
            onPressed: _next,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Pressable(
                onTap: _takePhoto,
                semanticLabel: 'Prendre une photo',
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: Radii.xlAll,
                      border: Border.all(
                        color: AppColors.borderStrong,
                        width: 2,
                      ),
                      image: _photo == null
                          ? null
                          : DecorationImage(
                              image: MemoryImage(_photo!),
                              fit: BoxFit.cover,
                            ),
                    ),
                    child: _photo != null
                        ? null
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 96,
                                height: 96,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: AppColors.brandGradient,
                                ),
                                child: const Icon(
                                  Icons.photo_camera_rounded,
                                  color: Colors.white,
                                  size: 48,
                                ),
                              ),
                              const SizedBox(height: Gap.md),
                              Text(
                                'Photographier la plaque',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ],
                          ),
                  ),
                ),
              ),
              const SizedBox(height: Gap.md),
              TextField(
                controller: _plate,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [LengthLimitingTextInputFormatter(14)],
                onChanged: (_) => setState(() {}),
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(letterSpacing: 2),
                decoration: const InputDecoration(
                  hintText: 'Plaque (facultatif) : DK-1234-AB',
                  prefixIcon: Icon(Icons.pin_outlined),
                ),
              ),
            ],
          ),
        ),
        _WStep.confirm => _ConfirmStep(
          key: const ValueKey('confirm'),
          index: index,
          total: steps.length,
          mode: _mode!,
          place: _place!,
          minutes: _minutes!,
          hasPhoto: _photo != null,
          plate: _plate.text,
          night: _night,
          starting: _starting,
          onBack: _back,
          onStart: _start,
        ),
      },
    );
  }

  Widget _grid(List<Widget> children) => GridView.count(
    crossAxisCount: 2,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    mainAxisSpacing: Gap.sm,
    crossAxisSpacing: Gap.sm,
    childAspectRatio: 1.15,
    children: children,
  );
}

class _ConfirmStep extends StatelessWidget {
  const _ConfirmStep({
    super.key,
    required this.index,
    required this.total,
    required this.mode,
    required this.place,
    required this.minutes,
    required this.hasPhoto,
    required this.plate,
    required this.night,
    required this.starting,
    required this.onBack,
    required this.onStart,
  });

  final int index;
  final int total;
  final TripMode mode;
  final SavedPlace place;
  final int minutes;
  final bool hasPhoto;
  final String plate;
  final bool night;
  final bool starting;
  final VoidCallback onBack;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final eta = DateTime.now().add(Duration(minutes: minutes));
    return ValueListenableBuilder(
      valueListenable: ContactsRepository.instance.contacts,
      builder: (context, contacts, _) => StepPage(
        title: 'Prêt à partir ?',
        voice: contacts.isEmpty
            ? 'Vous n’avez pas encore de proches. Ajoutez-en pour qu’ils suivent votre trajet.'
            : 'Vos ${contacts.length} proches vont suivre votre trajet. Appuyez sur Démarrer.',
        step: index,
        steps: total,
        onBack: onBack,
        button: contacts.isEmpty
            ? AppButton(
                label: 'Ajouter un proche',
                icon: Icons.person_add_alt_1_rounded,
                onPressed: () =>
                    Navigator.pushNamed(context, AppRoutes.contacts),
              )
            : Pressable(
                onTap: starting ? null : onStart,
                semanticLabel: 'Démarrer',
                child: Container(
                  height: 68,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: AppColors.successGradient,
                    borderRadius: Radii.lgAll,
                  ),
                  child: starting
                      ? const CircularProgressIndicator(
                          color: Color(0xFF053B2A),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.play_circle_fill_rounded,
                              color: Color(0xFF053B2A),
                              size: 32,
                            ),
                            const SizedBox(width: Gap.xs),
                            Text(
                              'Démarrer',
                              style: t.headlineSmall?.copyWith(
                                color: const Color(0xFF053B2A),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingsGroup(
              children: [
                _Line(
                  icon: mode.icon,
                  color: AppColors.brand,
                  text: mode.label,
                ),
                _Line(
                  icon: place.icon,
                  color: AppColors.success,
                  text: place.label,
                ),
                _Line(
                  icon: Icons.schedule_rounded,
                  color: AppColors.warning,
                  text: 'Arrivée vers ${clock(eta)}',
                ),
                if (hasPhoto || plate.isNotEmpty)
                  _Line(
                    icon: Icons.photo_camera_rounded,
                    color: AppColors.info,
                    text: plate.isNotEmpty
                        ? plate.toUpperCase()
                        : 'Photo du véhicule',
                  ),
              ],
            ),
            const SizedBox(height: Gap.lg),
            Text('Ils vont vous suivre', style: t.titleMedium),
            const SizedBox(height: Gap.sm),
            if (contacts.isEmpty)
              Text(
                'Aucun proche pour l’instant.',
                style: t.bodyMedium?.copyWith(color: AppColors.warning),
              )
            else
              Wrap(
                spacing: Gap.md,
                runSpacing: Gap.sm,
                children: [
                  for (final c in contacts)
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ContactAvatar(contact: c, size: 56),
                        const SizedBox(height: 4),
                        Text(c.name.split(' ').first, style: t.labelMedium),
                      ],
                    ),
                ],
              ),
            const SizedBox(height: Gap.lg),
            Row(
              children: [
                const Icon(
                  Icons.shield_rounded,
                  color: AppColors.textTertiary,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    night
                        ? 'De nuit, nous vérifions plus souvent que tout va bien.'
                        : 'Si vous n’arrivez pas, nous vous demandons si tout va bien, puis vos proches sont alertés.',
                    style: t.bodySmall?.copyWith(color: AppColors.textTertiary),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: 12),
    child: Row(
      children: [
        IconBadge(icon: icon, color: color, size: 44),
        const SizedBox(width: Gap.md),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.titleMedium),
        ),
      ],
    ),
  );
}

/// Lieu choisi : point + nom (trouvé, dicté ou déduit de la carte).
typedef PickedPlace = ({LatLng point, String? label});

/// Choix d'une destination : recherche écrite ou dictée, ou repère au centre
/// de la carte que l'on déplace.
class _MapPicker extends StatefulWidget {
  const _MapPicker({required this.title, required this.voice});

  final String title;
  final String voice;

  @override
  State<_MapPicker> createState() => _MapPickerState();
}

class _MapPickerState extends State<_MapPicker> {
  final _map = MapController();
  final _query = TextEditingController();
  final _focus = FocusNode();
  LatLng _center = dakar;
  String? _label;
  List<PlaceResult> _results = const [];
  bool _searching = false;
  Timer? _debounce;
  Timer? _reverseDebounce;

  @override
  void initState() {
    super.initState();
    Voice.instance.guide(widget.voice);
    final last = LocationService.instance.lastPosition.value;
    if (last != null) _center = LatLng(last.latitude, last.longitude);
    _locate();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _reverseDebounce?.cancel();
    _query.dispose();
    _focus.dispose();
    Speech.instance.stop();
    super.dispose();
  }

  Future<void> _locate() async {
    final p = await LocationService.instance
        .currentPosition()
        .timeout(const Duration(seconds: 4), onTimeout: () => null)
        .catchError((_) => null);
    if (p == null || !mounted) return;
    _map.move(LatLng(p.latitude, p.longitude), 16);
  }

  void _onQueryChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), () => _search(q));
  }

  Future<void> _search(String q) async {
    if (q.trim().length < 3) {
      setState(() => _results = const []);
      return;
    }
    setState(() => _searching = true);
    final r = await Geocoding.instance.search(q);
    if (!mounted) return;
    setState(() {
      _results = r;
      _searching = false;
    });
    if (r.isEmpty) {
      Voice.instance.guide(
        'Je n’ai pas trouvé ce lieu. Essayez autrement ou déplacez la carte.',
      );
    }
  }

  Future<void> _dictate() async {
    HapticFeedback.mediumImpact();
    Voice.instance.stop();
    _focus.unfocus();
    final text = await Speech.instance.listenOnce(
      onPartial: (t) => setState(() => _query.text = t),
    );
    if (!mounted) return;
    if (text == null) {
      showAppSnack(
        context,
        'Je n’ai rien entendu. Appuyez sur le micro et parlez.',
        icon: Icons.mic_off_rounded,
        color: AppColors.warning,
      );
      return;
    }
    _query.text = text;
    _search(text);
  }

  void _select(PlaceResult r) {
    HapticFeedback.selectionClick();
    _focus.unfocus();
    setState(() {
      _results = const [];
      _label = r.name;
      _query.text = r.name;
    });
    _center = r.point;
    _map.move(r.point, 17);
    Voice.instance.guide('${r.name}. Appuyez sur C’est ici.');
  }

  void _onMoved(LatLng c) {
    _center = c;
    // Nom du lieu sous le repère (seulement si rien n'a été choisi/écrit).
    if (_query.text.isNotEmpty) return;
    _reverseDebounce?.cancel();
    _reverseDebounce = Timer(const Duration(milliseconds: 900), () async {
      final name = await Geocoding.instance.reverse(c);
      if (mounted && _query.text.isEmpty) setState(() => _label = name);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          Positioned.fill(
            child: JammMap(
              controller: _map,
              center: _center,
              zoom: 15,
              onPositionChanged: _onMoved,
            ),
          ),
          // Repère central
          const IgnorePointer(
            child: Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: 48),
                child: Icon(
                  Icons.location_on_rounded,
                  size: 56,
                  color: AppColors.danger,
                  shadows: [Shadow(color: Colors.black54, blurRadius: 12)],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(Gap.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      GlassIconButton(
                        icon: Icons.close_rounded,
                        tooltip: 'Fermer',
                        onPressed: () => Navigator.pop(context),
                      ),
                      const SizedBox(width: Gap.sm),
                      Expanded(
                        child: Text(
                          widget.title,
                          style: t.titleLarge?.copyWith(
                            shadows: const [
                              Shadow(color: Colors.black, blurRadius: 8),
                            ],
                          ),
                        ),
                      ),
                      SpeakButton(widget.voice, size: 44),
                    ],
                  ),
                  const SizedBox(height: Gap.sm),
                  // Recherche : écrire ou parler
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: Radii.lgAll,
                      border: Border.all(color: AppColors.borderStrong),
                      boxShadow: const [
                        BoxShadow(color: Colors.black54, blurRadius: 16),
                      ],
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: Gap.md),
                        _searching
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.search_rounded,
                                color: AppColors.textSecondary,
                              ),
                        Expanded(
                          child: TextField(
                            controller: _query,
                            focusNode: _focus,
                            textInputAction: TextInputAction.search,
                            textCapitalization: TextCapitalization.sentences,
                            onChanged: _onQueryChanged,
                            onSubmitted: _search,
                            style: t.titleMedium,
                            decoration: const InputDecoration(
                              hintText: 'Écrire ou dire le lieu…',
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                            ),
                          ),
                        ),
                        if (_query.text.isNotEmpty)
                          IconButton(
                            tooltip: 'Effacer',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => setState(() {
                              _query.clear();
                              _results = const [];
                              _label = null;
                            }),
                          ),
                        ValueListenableBuilder(
                          valueListenable: Speech.instance.listening,
                          builder: (context, on, _) => Padding(
                            padding: const EdgeInsets.all(6),
                            child: Pressable(
                              onTap: on ? Speech.instance.stop : _dictate,
                              semanticLabel: 'Dire le lieu',
                              child: AnimatedContainer(
                                duration: Motion.fast,
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: on
                                      ? AppColors.dangerGradient
                                      : AppColors.brandGradient,
                                ),
                                child: Icon(
                                  on ? Icons.stop_rounded : Icons.mic_rounded,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_results.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: Gap.xs),
                      constraints: const BoxConstraints(maxHeight: 300),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: Radii.lgAll,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          itemCount: _results.length,
                          separatorBuilder: (_, _) => const Divider(),
                          itemBuilder: (_, i) {
                            final r = _results[i];
                            return ListTile(
                              leading: const Icon(
                                Icons.place_rounded,
                                color: AppColors.success,
                              ),
                              title: Text(r.name, style: t.titleSmall),
                              subtitle: Text(
                                r.detail,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.bodySmall?.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              onTap: () => _select(r),
                            );
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Positioned(
            left: Gap.page,
            right: Gap.page,
            bottom: MediaQuery.paddingOf(context).bottom + Gap.lg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_label != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: Gap.sm),
                    padding: const EdgeInsets.all(Gap.sm),
                    decoration: BoxDecoration(
                      color: AppColors.background.withValues(alpha: 0.9),
                      borderRadius: Radii.mdAll,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.place_rounded,
                          color: AppColors.danger,
                        ),
                        const SizedBox(width: Gap.xs),
                        Expanded(
                          child: Text(
                            _label!,
                            style: t.titleSmall,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                Row(
                  children: [
                    GlassIconButton(
                      icon: Icons.my_location_rounded,
                      tooltip: 'Ma position',
                      size: 60,
                      onPressed: _locate,
                    ),
                    const SizedBox(width: Gap.sm),
                    Expanded(
                      child: AppButton(
                        label: 'C’est ici',
                        icon: Icons.check_rounded,
                        onPressed: () {
                          final typed = _query.text.trim();
                          Navigator.pop<PickedPlace>(context, (
                            point: _center,
                            label: _label ?? (typed.isEmpty ? null : typed),
                          ));
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
