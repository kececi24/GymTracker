import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../shared/rive/gimo_mascot_view.dart';
import '../../../../shared/widgets/gymvia/coaching_preferences.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../shared/widgets/gym_hero_backdrop.dart';
import '../../application/coach_purpose.dart';
import '../../../workouts/domain/training_programs.dart';
import '../../data/coach_repository.dart';
import '../widgets/coach_hub_card.dart';
import '../widgets/coach_permissions_sheet.dart';
import 'coach_chat_screen.dart';

// Keep the legacy chat screen available for a later hub entry.
// import 'legacy_coach_chats_screen.dart';

/// Responsive 2x2 AI Coach Hub replacing the single direct chat entry point.
/// Mirrors [WorkoutHubScreen] spacing, typography, backdrop, and reduced-motion rules.
class CoachHubScreen extends ConsumerStatefulWidget {
  const CoachHubScreen({
    required this.onReviewProgram,
    this.catalogue = const [],
    this.readCatalogue,
    this.onWorkoutSaved,
    this.onProgramSaved,
    this.onStartSuggestedWorkout,
    this.onCustomExerciseCreated,
    this.showBackButton = true,
    super.key,
  });

  final ValueChanged<Map<String, dynamic>> onReviewProgram;
  final List<Map<String, dynamic>> catalogue;
  final Future<List<Map<String, dynamic>>> Function()? readCatalogue;
  final VoidCallback? onWorkoutSaved;
  final VoidCallback? onProgramSaved;
  final ValueChanged<TrainingProgram>? onStartSuggestedWorkout;
  final ValueChanged<Map<String, dynamic>>? onCustomExerciseCreated;
  final bool showBackButton;

  @override
  ConsumerState<CoachHubScreen> createState() => _CoachHubScreenState();
}

class _CoachHubScreenState extends ConsumerState<CoachHubScreen>
    with SingleTickerProviderStateMixin {
  static const _cardOrder = [
    CoachPurpose.logging,
    CoachPurpose.programCreation,
    CoachPurpose.nutrition,
    CoachPurpose.insights,
  ];
  late final AnimationController _shineController;
  late List<Map<String, dynamic>> _catalogue;
  Map<CoachPurpose, String> _linkedConversations = {};
  bool? _available;
  bool _shimmerStarted = false;
  bool _loading = true;
  bool _openingPurpose = false;

  @override
  void initState() {
    super.initState();
    _catalogue = List<Map<String, dynamic>>.from(widget.catalogue);
    _shineController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    unawaited(_syncHubState());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateAnimation();
  }

  void _updateAnimation() {
    if (!MediaQuery.disableAnimationsOf(context)) {
      // A single staggered sweep on entry, never a perpetual background ticker.
      if (!_shimmerStarted) {
        _shimmerStarted = true;
        _shineController.forward(from: 0);
      }
    } else {
      _shineController.stop();
    }
  }

  @override
  void dispose() {
    _shineController.dispose();
    super.dispose();
  }

  Future<void> _syncHubState() async {
    final repo = ref.read(coachRepositoryProvider);
    // Load cached links first for instant UI feedback, then reconcile with server.
    final owner = repo.currentOwnerUid;
    if (owner != null && owner.isNotEmpty) {
      final cached = await ref.read(coachLinkStoreProvider).readForOwner(owner);
      if (mounted && cached.isNotEmpty) {
        setState(() => _linkedConversations = cached);
      }
    }

    try {
      final status = await repo.getStatus();
      final reconciled = await repo.reconcileLinks();
      if (!mounted) return;
      setState(() {
        _available = status.available;
        _linkedConversations = reconciled;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _available ??= false;
        _loading = false;
      });
    }
  }

  Future<void> _openPurpose(CoachPurpose purpose, {String? prompt}) async {
    if (_openingPurpose) return;
    _openingPurpose = true;
    try {
      final owner = ref.read(coachRepositoryProvider).currentOwnerUid;
      final catalogue = await widget.readCatalogue?.call() ?? _catalogue;
      if (!mounted ||
          ModalRoute.of(context)?.isCurrent != true ||
          owner != ref.read(coachRepositoryProvider).currentOwnerUid) {
        return;
      }
      final program = await Navigator.of(context).push<TrainingProgram>(
        MaterialPageRoute<TrainingProgram>(
          builder: (_) => CoachChatScreen(
            purpose: purpose,
            initialPrompt: prompt,
            canStartSuggestedWorkout: widget.onStartSuggestedWorkout != null,
            onReviewProgram: widget.onReviewProgram,
            catalogue: catalogue,
            onWorkoutSaved: widget.onWorkoutSaved,
            onProgramSaved: widget.onProgramSaved,
            onCustomExerciseCreated: (created) {
              _catalogue = [..._catalogue, created];
              widget.onCustomExerciseCreated?.call(created);
            },
          ),
        ),
      );
      if (!mounted ||
          owner != ref.read(coachRepositoryProvider).currentOwnerUid) {
        return;
      }
      if (program != null && widget.onStartSuggestedWorkout != null) {
        final start = widget.onStartSuggestedWorkout!;
        // In the Train entry this hub is itself a pushed route. In the Coach
        // tab it is embedded and the shell selects Train instead.
        if (widget.showBackButton && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
        start(program);
      } else {
        unawaited(_syncHubState());
      }
    } finally {
      _openingPurpose = false;
    }
  }

  // Previous coach chats remain available in LegacyCoachChatsScreen. Restore
  // this navigation when the hub entry is brought back.
  // Future<void> _openLegacyChats() async {
  //   await Navigator.of(context).push(
  //     MaterialPageRoute<void>(
  //       builder: (_) => LegacyCoachChatsScreen(
  //         onReviewProgram: widget.onReviewProgram,
  //         catalogue: _catalogue,
  //       ),
  //     ),
  //   );
  // }

  Future<void> _openPermissionsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CoachPermissionsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final animationsEnabled = !MediaQuery.disableAnimationsOf(context);
    final owner = ref.watch(coachRepositoryProvider).currentOwnerUid ?? '';
    final preferences =
        ref.watch(coachingPreferencesProvider.select((all) => all[owner])) ??
        const CoachingPreferences();

    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(
        children: [
          const Positioned.fill(
            child: GymHeroBackdrop(showAccentGlow: true, gridOpacity: .11),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final maxWidth = (constraints.maxWidth - 24).clamp(0.0, 900.0);
                final twoColumns = maxWidth >= 320;
                final cardWidth = twoColumns ? (maxWidth - 12) / 2 : maxWidth;

                return SingleChildScrollView(
                  key: const Key('coach-hub-screen'),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Stack(
                      children: [
                        const Positioned.fill(
                          child: GymHeroBackdrop(
                            showAccentGlow: true,
                            gridOpacity: .11,
                          ),
                        ),
                        Align(
                          alignment: Alignment.topCenter,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 12, 12, 40),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 900),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      if (widget.showBackButton) ...[
                                        Semantics(
                                          button: true,
                                          container: true,
                                          excludeSemantics: true,
                                          label: 'Back to workout',
                                          child: InkWell(
                                            key: const Key('coach-hub-back'),
                                            onTap: () =>
                                                Navigator.of(context).pop(),
                                            customBorder: const CircleBorder(),
                                            child: Container(
                                              width: 48,
                                              height: 48,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: colors.card,
                                                border: Border.all(
                                                  color: colors.text.withValues(
                                                    alpha: .12,
                                                  ),
                                                ),
                                              ),
                                              child: Icon(
                                                Icons.chevron_left,
                                                size: 24,
                                                color: colors.text,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                      ],
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'GYMVIA COACH',
                                              style: GymTypography.display(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 1.5,
                                                color: colors.accent,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'AI COACH',
                                              style: GymTypography.display(
                                                fontSize: 26,
                                                fontWeight: FontWeight.w700,
                                                color: colors.text,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (!_loading && _available != null)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: colors.card,
                                            borderRadius: BorderRadius.circular(
                                              99,
                                            ),
                                            border: Border.all(
                                              color: colors.hairline,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                width: 7,
                                                height: 7,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: _available!
                                                      ? colors.green
                                                      : colors.muted,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                _available!
                                                    ? 'ONLINE'
                                                    : 'OFFLINE',
                                                style: GymTypography.display(
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w700,
                                                  letterSpacing: .7,
                                                  color: _available!
                                                      ? colors.green
                                                      : colors.muted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      const SizedBox(width: 8),
                                      Semantics(
                                        button: true,
                                        label: 'Coach data settings',
                                        child: Material(
                                          color: colors.card,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            side: BorderSide(
                                              color: colors.hairline,
                                            ),
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          child: InkWell(
                                            key: const Key(
                                              'coach-hub-settings',
                                            ),
                                            onTap: _openPermissionsSheet,
                                            child: SizedBox(
                                              width: 48,
                                              height: 48,
                                              child: Icon(
                                                Icons.more_horiz_rounded,
                                                color: colors.text,
                                                size: 24,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Wrap(
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 8,
                                    children: [
                                      GimoMascotView(
                                        key: const Key('coach-hub-gimo'),
                                        size: 54,
                                        pose: preferences.vibe.pose,
                                      ),
                                      const Text('Gimo AI'),
                                      ActionChip(
                                        key: const Key('coach-hub-vibe'),
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.padded,
                                        label: Text(preferences.vibe.label),
                                        onPressed: () =>
                                            showModalBottomSheet<void>(
                                              context: context,
                                              useSafeArea: true,
                                              isScrollControlled: true,
                                              builder: (_) =>
                                                  SingleChildScrollView(
                                                    child:
                                                        CoachingPreferencesEditor(
                                                          uid: owner,
                                                        ),
                                                  ),
                                            ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: Text(
                                      'Choose a dedicated space. Each card keeps its own conversation.',
                                      style: GymTypography.body(
                                        fontSize: 14,
                                        color: colors.muted,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  Wrap(
                                    spacing: 12,
                                    runSpacing: 12,
                                    children: [
                                      for (final (index, config)
                                          in _cardOrder
                                              .map(coachConfigFor)
                                              .indexed)
                                        CoachHubCard(
                                          config: config,
                                          width: cardWidth,
                                          onTap: () =>
                                              _openPurpose(config.purpose),
                                          shineAnimation: _shineController,
                                          shineIndex: index,
                                          animationsEnabled: animationsEnabled,
                                          hasSavedHistory: _linkedConversations
                                              .containsKey(config.purpose),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 20),
                                  Text(
                                    'Instant prompts',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: [
                                      for (final purpose in [
                                        CoachPurpose.insights,
                                        CoachPurpose.nutrition,
                                        CoachPurpose.programCreation,
                                      ])
                                        ActionChip(
                                          key: ValueKey(
                                            'coach-instant-${purpose.name}',
                                          ),
                                          label: Text(
                                            coachConfigFor(purpose)
                                                .prompts
                                                .first,
                                          ),
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.padded,
                                          onPressed: () => _openPurpose(
                                            purpose,
                                            prompt: coachConfigFor(purpose)
                                                .prompts
                                                .first,
                                          ),
                                        ),
                                    ],
                                  ),
                                  // Restore the legacy tile when previous chats are
                                  // ready to be shown on this hub again.
                                  // _HubSecondaryTile(
                                  //   tileKey: const Key('coach-hub-legacy'),
                                  //   icon: Icons.history_rounded,
                                  //   title: 'Previous coach chats',
                                  //   subtitle: 'View earlier unclassified conversations',
                                  //   onTap: _openLegacyChats,
                                  // ),
                                  // The lower access tile is replaced by the header
                                  // three-dot button; keep it here for easy reversal.
                                  // _HubSecondaryTile(
                                  //   tileKey: const Key('coach-hub-permissions'),
                                  //   icon: Icons.shield_outlined,
                                  //   title: 'Data access permissions',
                                  //   subtitle: 'Manage workout history and goals access per coach',
                                  //   onTap: _openPermissionsSheet,
                                  // ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// Kept for the previous-chat entry when it returns to the hub.
// ignore: unused_element
class _HubSecondaryTile extends StatelessWidget {
  const _HubSecondaryTile({
    required this.tileKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Key tileKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: tileKey,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(icon, color: colors.muted, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GymTypography.body(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colors.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: GymTypography.body(
                        fontSize: 12,
                        color: colors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
