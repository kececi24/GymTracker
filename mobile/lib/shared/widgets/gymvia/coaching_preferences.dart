import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/gym_theme.dart';
import '../../rive/gymvia_rive.dart';
import 'gymvia_card.dart';

enum CoachVibe {
  hype('HYPE', GimoPose.flex),
  chill('CHILL', GimoPose.wave),
  strict('STRICT', GimoPose.getReady);

  const CoachVibe(this.label, this.pose);
  final String label;
  final GimoPose pose;
}

// These are display preferences, not training history or an instruction to the AI.
// Scope them to the signed-in owner rather than leaking them to the next account.
@immutable
class CoachingPreferences {
  const CoachingPreferences({
    this.vibe = CoachVibe.hype,
    this.zones = const {},
  });
  final CoachVibe vibe;
  final Set<FocusZone> zones;
}

class CoachingPreferencesController
    extends Notifier<Map<String, CoachingPreferences>> {
  @override
  Map<String, CoachingPreferences> build() => const {};

  CoachingPreferences _for(String uid) =>
      state[uid] ?? const CoachingPreferences();

  void setVibe(String uid, CoachVibe vibe) {
    state = {
      ...state,
      uid: CoachingPreferences(vibe: vibe, zones: _for(uid).zones),
    };
  }

  void setZone(String uid, FocusZone zone, bool selected) {
    final old = _for(uid);
    if (old.zones.contains(zone) == selected) return;
    final next = {...old.zones};
    if (selected) {
      next.add(zone);
    } else {
      next.remove(zone);
    }
    state = {
      ...state,
      uid: CoachingPreferences(vibe: old.vibe, zones: Set.unmodifiable(next)),
    };
  }

  void toggle(String uid, FocusZone zone) =>
      setZone(uid, zone, !_for(uid).zones.contains(zone));
}

final coachingPreferencesProvider =
    NotifierProvider<
      CoachingPreferencesController,
      Map<String, CoachingPreferences>
    >(CoachingPreferencesController.new);

class FocusSilhouette extends StatelessWidget {
  const FocusSilhouette({
    required this.zones,
    this.height = 116,
    this.onZoneChanged,
    super.key,
  });
  final Set<FocusZone> zones;
  final double height;
  final void Function(FocusZone, bool)? onZoneChanged;
  @override
  Widget build(BuildContext context) => RiveFocusMusclesBody(
    height: height,
    onZoneChanged: onZoneChanged,
    width: height * .7,
    chest: zones.contains(FocusZone.chest),
    arms: zones.contains(FocusZone.arms),
    abs: zones.contains(FocusZone.abs),
    back: zones.contains(FocusZone.back),
    legs: zones.contains(FocusZone.legs),
    semanticLabel: zones.isEmpty
        ? 'No focus zones selected'
        : 'Focus: ${zones.map((z) => z.name).join(', ')}',
  );
}

class CoachingPreferencesEditor extends ConsumerWidget {
  const CoachingPreferencesEditor({
    required this.uid,
    this.showVibe = true,
    super.key,
  });
  final String uid;
  final bool showVibe;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs =
        ref.watch(coachingPreferencesProvider.select((all) => all[uid])) ??
        const CoachingPreferences();
    final change = ref.read(coachingPreferencesProvider.notifier);
    return GymViaCard(
      key: const Key('focus-preferences-editor'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Focus muscles', style: Theme.of(context).textTheme.titleMedium),
          Text(
            'Select the areas you want to focus on this session.',
            style: TextStyle(color: context.gym.muted),
          ),
          Center(
            child: FocusSilhouette(
              zones: prefs.zones,
              height: 172,
              onZoneChanged: (zone, on) => change.setZone(uid, zone, on),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final zone in FocusZone.values)
                FilterChip(
                  key: ValueKey('focus-zone-${zone.name}'),
                  label: Text(
                    zone.name[0].toUpperCase() + zone.name.substring(1),
                  ),
                  selected: prefs.zones.contains(zone),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: (_) => change.toggle(uid, zone),
                ),
            ],
          ),
          if (showVibe) ...[
            const SizedBox(height: 14),
            Text('Coach vibe', style: Theme.of(context).textTheme.titleMedium),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final vibe in CoachVibe.values)
                  ChoiceChip(
                    key: ValueKey('coach-vibe-${vibe.name}'),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    label: Text(vibe.label),
                    selected: vibe == prefs.vibe,
                    onSelected: (_) => change.setVibe(uid, vibe),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
