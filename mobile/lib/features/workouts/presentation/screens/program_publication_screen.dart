import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../profile/presentation/widgets/community_safety.dart';
import '../../domain/shared_programs.dart';
import '../controllers/program_publication_controller.dart';
import '../widgets/shared_program_widgets.dart';
import '../widgets/workout_library_button.dart';

/// Lets an owner preview, publish, update, and unpublish one program.
class ProgramPublicationScreen extends ConsumerStatefulWidget {
  const ProgramPublicationScreen({
    required this.repository,
    required this.programId,
    this.customExerciseIds = const {},
    this.imperial = false,
    super.key,
  });

  final SharedProgramRepository repository;
  final String programId;

  /// Exercises the owner created, which cannot be part of a public plan.
  final Set<String> customExerciseIds;
  final bool imperial;

  @override
  ConsumerState<ProgramPublicationScreen> createState() =>
      _ProgramPublicationScreenState();
}

class _ProgramPublicationScreenState
    extends ConsumerState<ProgramPublicationScreen> {
  late final ProgramPublicationController _controller =
      ProgramPublicationController(widget.repository, widget.programId);
  bool _checkingTerms = false;

  @override
  void initState() {
    super.initState();
    unawaited(_controller.load());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The server only publishes for accounts that accepted the current terms.
  Future<void> _publish() async {
    final uid = ref.read(authControllerProvider).uid;
    if (_checkingTerms || uid == null) return;
    setState(() => _checkingTerms = true);
    final accepted = await ensureCommunityTerms(context, ref, uid);
    if (!mounted) return;
    setState(() => _checkingTerms = false);
    if (accepted) await _controller.publish();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final current = _controller.current;
      final ready =
          current != null && !_controller.loadFailed && !_controller.loading;
      final customNames = {
        for (final exercise in current?.exercises ?? const [])
          if (widget.customExerciseIds.contains(exercise.exerciseId))
            exercise.name as String,
      };
      return SharedProgramScaffold(
        title: 'SHARE PUBLICLY',
        canPop: !_controller.saving,
        footer: ready ? _actions(context, customNames.isNotEmpty) : null,
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          children: [
            if (ready)
              ..._content(context, current, customNames)
            else if (_controller.loadFailed && !_controller.loading)
              SharedProgramMessage(
                message:
                    'Could not check whether this plan is public. Check your '
                    'connection.',
                actionLabel: 'Try again',
                onAction: _controller.load,
              )
            else
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Loading sharing status',
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );

  List<Widget> _content(
    BuildContext context,
    SharedProgram current,
    Set<String> customNames,
  ) {
    final published = _controller.published;
    return [
      _status(context),
      const SizedBox(height: 12),
      if (_controller.hasPrivateEdits)
        _note(
          context,
          'You have edited this program since publishing it. Those edits stay '
          'private until you update the public version.',
        )
      else if (published != null)
        _note(
          context,
          'If you edit this program, your changes stay private until you '
          'update the public version here.',
        ),
      if (customNames.isNotEmpty)
        _note(
          context,
          'Plans with custom exercises cannot be published. Replace '
          '${customNames.join(', ')} with a library exercise to share this '
          'version.',
        ),
      _note(
        context,
        'Any signed-in GymVia member can see the title and exercise targets '
        'below. Your description, workout history, and profile are not '
        'included. Unpublishing does not remove copies people already '
        'imported.',
      ),
      const SizedBox(height: 8),
      Text(
        published == null ? 'WHAT WILL BE PUBLIC' : 'WHAT IS PUBLIC NOW',
        style: GymTypography.display(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: context.gym.muted,
          letterSpacing: 1.2,
        ),
      ),
      const SizedBox(height: 10),
      SharedProgramContent(
        program: published ?? current,
        imperial: widget.imperial,
      ),
      if (_controller.hasPrivateEdits) ...[
        const SizedBox(height: 12),
        Text(
          'AFTER YOU UPDATE',
          style: GymTypography.display(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: context.gym.muted,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 10),
        SharedProgramContent(program: current, imperial: widget.imperial),
      ],
    ];
  }

  Widget _status(BuildContext context) {
    final colors = context.gym;
    final public = _controller.isPublished;
    return Semantics(
      liveRegion: true,
      child: Row(
        children: [
          Icon(
            public ? Icons.public : Icons.lock_outline,
            size: 20,
            color: public ? colors.accent : colors.muted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              public ? 'Public' : 'Private',
              key: const Key('program-publication-status'),
              style: GymTypography.display(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: colors.text,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _note(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: GymTypography.body(
        fontSize: 13,
        color: context.gym.muted,
        height: 1.45,
      ),
    ),
  );

  Widget _actions(BuildContext context, bool hasCustomExercise) {
    final saving = _controller.saving || _checkingTerms;
    final public = _controller.isPublished;
    final canUpdate = _controller.hasPrivateEdits && !hasCustomExercise;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_controller.error case final error?)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                error,
                key: const Key('program-publication-error'),
                style: GymTypography.body(
                  fontSize: 13,
                  color: context.gym.text,
                ),
              ),
            ),
          ),
        if (!public)
          WorkoutLibraryButton(
            key: const Key('program-publish'),
            text: saving ? 'Saving…' : 'Publish plan',
            onTap: saving || hasCustomExercise ? null : _publish,
          )
        else ...[
          if (canUpdate) ...[
            WorkoutLibraryButton(
              key: const Key('program-republish'),
              text: saving ? 'Saving…' : 'Update public version',
              onTap: saving ? null : _publish,
            ),
            const SizedBox(height: 8),
          ],
          SharedProgramSecondaryButton(
            key: const Key('program-unpublish'),
            text: saving && !canUpdate ? 'Saving…' : 'Unpublish',
            onTap: saving ? null : _controller.unpublish,
          ),
        ],
      ],
    );
  }
}
