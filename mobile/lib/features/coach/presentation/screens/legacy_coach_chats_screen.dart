import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../shared/widgets/gym_hero_backdrop.dart';
import '../../application/coach_models.dart';
import '../../data/coach_repository.dart';
import 'coach_chat_screen.dart';

/// Displays unclassified legacy coach conversations created prior to the
/// four-purpose coach hub migration so users never lose previous chats.
class LegacyCoachChatsScreen extends ConsumerStatefulWidget {
  const LegacyCoachChatsScreen({
    required this.onReviewProgram,
    this.catalogue = const [],
    super.key,
  });

  final ValueChanged<Map<String, dynamic>> onReviewProgram;
  final List<Map<String, dynamic>> catalogue;

  @override
  ConsumerState<LegacyCoachChatsScreen> createState() =>
      _LegacyCoachChatsScreenState();
}

class _LegacyCoachChatsScreenState
    extends ConsumerState<LegacyCoachChatsScreen> {
  List<CoachConversationSummary> _chats = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref
          .read(coachRepositoryProvider)
          .listConversations(purpose: 'legacy');
      if (!mounted) return;
      setState(() {
        _chats = list;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load previous coach chats.';
      });
    }
  }

  String _formatUpdated(DateTime utc) {
    final local = utc.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$y-$m-$d · $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Scaffold(
      key: const Key('legacy-coach-chats-screen'),
      backgroundColor: colors.background,
      body: Stack(
        children: [
          const Positioned.fill(child: GymHeroBackdrop(showAccentGlow: false)),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Row(
                    children: [
                      IconButton(
                        key: const Key('legacy-chats-back'),
                        tooltip: 'Back to coach hub',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(
                          Icons.arrow_back_rounded,
                          color: colors.text,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'PREVIOUS COACH CHATS',
                          style: GymTypography.display(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: colors.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_loading) const LinearProgressIndicator(),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _error!,
                            style: GymTypography.body(
                              fontSize: 12,
                              color: colors.accent,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _load,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: !_loading && _chats.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'No previous legacy coach chats found.',
                              textAlign: TextAlign.center,
                              style: GymTypography.body(
                                fontSize: 14,
                                color: colors.muted,
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          itemCount: _chats.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = _chats[index];
                            return Material(
                              color: colors.card,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                                side: BorderSide(color: colors.hairline),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: ListTile(
                                key: Key('legacy-chat-${item.id}'),
                                leading: Icon(
                                  Icons.history_rounded,
                                  color: colors.muted,
                                ),
                                title: Text(
                                  'Previous Coach Chat ${index + 1}',
                                  style: GymTypography.body(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: colors.text,
                                  ),
                                ),
                                subtitle: Text(
                                  'Updated ${_formatUpdated(item.updatedAtUtc)}',
                                  style: GymTypography.body(
                                    fontSize: 12,
                                    color: colors.muted,
                                  ),
                                ),
                                trailing: Icon(
                                  Icons.chevron_right_rounded,
                                  color: colors.muted,
                                ),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => CoachChatScreen(
                                        legacyConversationId: item.id,
                                        onReviewProgram: widget.onReviewProgram,
                                        catalogue: widget.catalogue,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
