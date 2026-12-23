import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../domain/shared_programs.dart';
import '../widgets/shared_program_widgets.dart';
import '../widgets/workout_library_button.dart';

/// Why the preview closed. A `null` ID means the plan is no longer public.
class SharedProgramPreviewResult {
  const SharedProgramPreviewResult.imported(String this.importedProgramId);
  const SharedProgramPreviewResult.unavailable() : importedProgramId = null;

  final String? importedProgramId;
}

class SharedProgramPreviewScreen extends StatefulWidget {
  const SharedProgramPreviewScreen({
    required this.repository,
    required this.summary,
    this.imperial = false,
    super.key,
  });

  final SharedProgramRepository repository;
  final SharedProgramSummary summary;
  final bool imperial;

  @override
  State<SharedProgramPreviewScreen> createState() =>
      _SharedProgramPreviewScreenState();
}

class _SharedProgramPreviewScreenState
    extends State<SharedProgramPreviewScreen> {
  SharedProgram? _program;
  bool _loading = true;
  bool _unavailable = false;
  bool _importing = false;
  String? _importError;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (!_loading) setState(() => _loading = true);
    SharedProgram? program;
    var unavailable = false;
    try {
      program = await widget.repository.publishedProgram(widget.summary.id);
    } on SharedProgramUnavailable {
      unavailable = true;
    } catch (_) {
      // The missing program is shown as a retryable failure.
    }
    if (!mounted) return;
    setState(() {
      _program = program;
      _unavailable = unavailable;
      _loading = false;
    });
  }

  Future<void> _import() async {
    if (_importing) return;
    setState(() {
      _importing = true;
      _importError = null;
    });
    try {
      final id = await widget.repository.importProgram(widget.summary.id);
      if (!mounted) return;
      Navigator.of(context).pop(SharedProgramPreviewResult.imported(id));
      return;
    } on SharedProgramUnavailable {
      _unavailable = true;
    } on SharedProgramRejected catch (error) {
      _importError = error.message;
    } catch (_) {
      _importError =
          'Could not confirm the import. Try again; you will not get a '
          'second copy.';
    }
    if (mounted) setState(() => _importing = false);
  }

  void _close() =>
      Navigator.of(context).pop(const SharedProgramPreviewResult.unavailable());

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final program = _unavailable ? null : _program;
    return SharedProgramScaffold(
      title: 'PLAN PREVIEW',
      canPop: !_importing,
      footer: program == null
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_importError case final error?)
                  Semantics(
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        error,
                        style: GymTypography.body(
                          fontSize: 13,
                          color: colors.text,
                        ),
                      ),
                    ),
                  ),
                WorkoutLibraryButton(
                  key: const Key('shared-program-import'),
                  text: _importing
                      ? 'Importing…'
                      : _importError == null
                      ? 'Import to My Programs'
                      : 'Try import again',
                  onTap: _importing ? null : _import,
                ),
              ],
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        children: [
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Loading plan',
                ),
              ),
            )
          else if (_unavailable)
            SharedProgramMessage(
              message: 'This plan is no longer public.',
              actionLabel: 'Back to public plans',
              onAction: _close,
            )
          else if (program == null)
            SharedProgramMessage(
              message: 'Could not load this plan. Check your connection.',
              actionLabel: 'Try again',
              onAction: _load,
            )
          else ...[
            SharedProgramContent(program: program, imperial: widget.imperial),
            const SizedBox(height: 9),
            Text(
              'Importing creates a private copy. You can edit it freely, and '
              'later changes to the public plan will not affect it.',
              style: GymTypography.body(
                fontSize: 13,
                color: colors.muted,
                height: 1.45,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
