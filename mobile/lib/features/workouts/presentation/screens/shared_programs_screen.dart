import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../domain/shared_programs.dart';
import '../controllers/shared_programs_controller.dart';
import '../widgets/shared_program_widgets.dart';
import 'shared_program_preview_screen.dart';

/// Browses plans other people have published.
///
/// Pops with the new program's ID after an import.
class SharedProgramsScreen extends StatefulWidget {
  const SharedProgramsScreen({
    required this.repository,
    this.ownProgramIds = const {},
    this.imperial = false,
    super.key,
  });

  final SharedProgramRepository repository;
  final Set<String> ownProgramIds;
  final bool imperial;

  @override
  State<SharedProgramsScreen> createState() => _SharedProgramsScreenState();
}

class _SharedProgramsScreenState extends State<SharedProgramsScreen> {
  late final SharedProgramsController _controller = SharedProgramsController(
    widget.repository,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_controller.refresh());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _open(SharedProgramSummary program) async {
    final result = await Navigator.of(context).push<SharedProgramPreviewResult>(
      MaterialPageRoute(
        builder: (_) => SharedProgramPreviewScreen(
          repository: widget.repository,
          summary: program,
          imperial: widget.imperial,
        ),
      ),
    );
    if (!mounted || result == null) return;
    if (result.importedProgramId case final id?) {
      Navigator.of(context).pop(id);
    } else {
      _controller.remove(program.id);
    }
  }

  @override
  Widget build(BuildContext context) => SharedProgramScaffold(
    title: 'PUBLIC PLANS',
    body: ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => RefreshIndicator(
        onRefresh: _controller.refresh,
        child: _list(context),
      ),
    ),
  );

  Widget _list(BuildContext context) {
    final items = _controller.items;
    return ListView(
      key: const Key('shared-programs-list'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: [
        Text(
          'Plans shared by GymVia members. Import one to get your own private '
          'copy to edit.',
          style: GymTypography.body(
            fontSize: 13,
            color: context.gym.muted,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 16),
        if (_controller.loadFailed)
          SharedProgramMessage(
            message: 'Could not load public plans. Check your connection.',
            actionLabel: 'Try again',
            onAction: _controller.refresh,
          )
        else if (_controller.loading && items.isEmpty)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading public plans',
              ),
            ),
          )
        else if (items.isEmpty && !_controller.hasMore)
          const SharedProgramMessage(
            message:
                'No public plans yet. You can publish one of your own from '
                'My Programs.',
          ),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _row(context, item),
          ),
        if (_controller.loadingMore)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading more plans',
              ),
            ),
          )
        else if (_controller.hasMore && !_controller.loadFailed) ...[
          if (_controller.loadMoreFailed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Could not load more plans.',
                textAlign: TextAlign.center,
                style: GymTypography.body(color: context.gym.muted),
              ),
            ),
          SharedProgramSecondaryButton(
            key: const Key('shared-programs-load-more'),
            text: _controller.loadMoreFailed ? 'Try again' : 'Load more',
            onTap: _controller.loading ? null : _controller.loadMore,
          ),
        ],
      ],
    );
  }

  Widget _row(BuildContext context, SharedProgramSummary item) {
    final colors = context.gym;
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('shared-program-${item.id}'),
        onTap: () => _open(item),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.ownProgramIds.contains(item.id))
                        Text(
                          'Your plan',
                          style: GymTypography.display(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: colors.accent,
                          ),
                        ),
                      Text(
                        item.title,
                        style: GymTypography.display(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: colors.text,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right, size: 20, color: colors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
