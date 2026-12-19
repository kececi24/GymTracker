import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';
import '../progress/presentation/progress_formatters.dart';
import 'training_programs.dart';

class WorkoutLibraryScreen extends StatefulWidget {
  const WorkoutLibraryScreen({
    required this.onBack,
    required this.onStart,
    required this.programs,
    required this.history,
    required this.onEdit,
    required this.onCreate,
    this.imperial = false,
    super.key,
  });

  final VoidCallback onBack;
  final ValueChanged<TrainingProgram> onStart;
  final List<TrainingProgram> programs;
  final List<Map<String, dynamic>> history;
  final ValueChanged<TrainingProgram> onEdit;
  final VoidCallback onCreate;
  final bool imperial;

  @override
  State<WorkoutLibraryScreen> createState() => _WorkoutLibraryScreenState();
}

class _WorkoutLibraryScreenState extends State<WorkoutLibraryScreen> {
  final ScrollController _scrollController = ScrollController();
  String _filter = 'All';
  TrainingProgram? _selected;
  String? _movement;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _showFromTop(VoidCallback update) {
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    setState(update);
  }

  void _back() {
    if (_movement != null) {
      _showFromTop(() => _movement = null);
    } else if (_selected != null) {
      _showFromTop(() => _selected = null);
    } else {
      widget.onBack();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        gradient: RadialGradient(
          center: const Alignment(1, -1),
          radius: 0.9,
          colors: [colors.accent.withValues(alpha: .12), colors.background],
          stops: const [0, 1],
        ),
      ),
      child: ListView(
        key: const Key('workout-library-screen'),
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
        children: [
          _header(context),
          const SizedBox(height: 22),
          if (_movement != null && _selected != null)
            _history(context, _selected!, _movement!)
          else if (_selected != null)
            _detail(context, _selected!)
          else
            _browse(context),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
    final colors = context.gym;
    final title =
        _movement ?? (_selected == null ? 'LIBRARY' : 'WORKOUT DETAILS');
    final eyebrow = _movement == null ? 'GYMVIA' : _selected!.name;
    return Row(
      children: [
        Semantics(
          button: true,
          container: true,
          excludeSemantics: true,
          label: 'Back to workouts',
          child: InkWell(
            key: const Key('library-back'),
            onTap: _back,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: colors.card,
                border: Border.all(color: colors.text.withValues(alpha: .12)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.arrow_back, size: 18, color: colors.text),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow.toUpperCase(),
                style: GymTypography.display(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: colors.accent,
                  letterSpacing: 1.44,
                  height: 1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GymTypography.display(
                  fontSize: 23,
                  fontWeight: FontWeight.w700,
                  color: colors.text,
                  height: 1,
                ),
              ),
            ],
          ),
        ),
        if (_selected == null) ...[
          const SizedBox(width: 12),
          IconButton.outlined(
            key: const Key('workout-library-create'),
            tooltip: 'Create program',
            onPressed: widget.onCreate,
            style: IconButton.styleFrom(
              minimumSize: const Size.square(48),
              backgroundColor: colors.card,
              foregroundColor: colors.accent,
              side: BorderSide(color: colors.hairline),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.add_rounded, size: 22),
          ),
        ],
      ],
    );
  }

  Widget _browse(BuildContext context) {
    final programs = widget.programs.where(
      (program) => _filter == 'All' || program.category == _filter,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final category in [
                'All',
                ...widget.programs.map((program) => program.category).toSet(),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _filterButton(context, category),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final program in programs)
          Padding(
            padding: const EdgeInsets.only(bottom: 13),
            child: _programCard(context, program),
          ),
        _primaryButton(context, 'CREATE PROGRAM', widget.onCreate),
      ],
    );
  }

  Widget _filterButton(BuildContext context, String category) {
    final colors = context.gym;
    final selected = _filter == category;
    return InkWell(
      key: Key('library-filter-$category'),
      onTap: () => setState(() => _filter = category),
      borderRadius: BorderRadius.circular(99),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? colors.accent : colors.card,
          border: Border.all(
            color: selected
                ? colors.accent
                : colors.text.withValues(alpha: .12),
          ),
          borderRadius: BorderRadius.circular(99),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: colors.accent.withValues(alpha: .28),
                    blurRadius: 14,
                  ),
                ]
              : null,
        ),
        child: Text(
          category,
          style: GymTypography.body(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: selected ? Colors.white : colors.muted,
          ),
        ),
      ),
    );
  }

  Widget _programCard(BuildContext context, TrainingProgram program) {
    final colors = context.gym;
    return Container(
      key: Key('program-card-${program.name}'),
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 180),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.card,
        border: Border.all(color: colors.accent.withValues(alpha: .16)),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Stack(
        children: [
          Positioned.fill(child: _programArt(context, program, compact: true)),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    colors.card,
                    colors.card.withValues(alpha: .9),
                    colors.card.withValues(alpha: 0),
                  ],
                  stops: const [0, .58, 1],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 55, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  program.category.toUpperCase(),
                  style: GymTypography.display(
                    fontSize: 9.6,
                    fontWeight: FontWeight.w600,
                    color: colors.accent,
                    letterSpacing: .96,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  program.name,
                  style: GymTypography.display(
                    fontSize: 27,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 7),
                SizedBox(
                  width: 210,
                  child: Text(
                    program.description,
                    style: GymTypography.body(
                      fontSize: 13.2,
                      color: colors.muted,
                      height: 1.45,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 13,
                  runSpacing: 6,
                  children: [
                    _inlineStat(
                      context,
                      Icons.access_time_outlined,
                      '${program.minutes} min',
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox.square(
                          dimension: 14,
                          child: CustomPaint(
                            painter: _DumbbellPainter(colors.accent),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${program.moves.length}',
                          style: GymTypography.body(
                            fontSize: 10.8,
                            color: colors.text,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            right: 14,
            top: 14,
            child: Container(
              width: 29,
              height: 29,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.accent,
                boxShadow: [
                  BoxShadow(
                    color: colors.accent.withValues(alpha: .35),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: const Icon(
                Icons.arrow_forward,
                size: 11,
                color: Colors.white,
              ),
            ),
          ),
          Positioned.fill(
            child: Semantics(
              button: true,
              label: 'Explore ${program.name}',
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: Key('explore-${program.name}'),
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => _showFromTop(() => _selected = program),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _programArt(
    BuildContext context,
    TrainingProgram program, {
    bool compact = false,
  }) {
    final colors = context.gym;
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [colors.card, colors.background],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(.44, -.4),
                radius: .55,
                colors: [
                  program.accent.withValues(alpha: .33),
                  program.accent.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          right: 24,
          top: compact ? 12 : 0,
          bottom: compact ? null : 0,
          child: Center(
            child: SizedBox.square(
              dimension: compact ? 68 : 76,
              child: CustomPaint(
                painter: _DumbbellPainter(
                  program.accent.withValues(alpha: .44),
                  glow: true,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _inlineStat(BuildContext context, IconData icon, String text) {
    final colors = context.gym;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: colors.accent),
        const SizedBox(width: 4),
        Text(
          text,
          style: GymTypography.body(
            fontSize: 10.8,
            fontWeight: FontWeight.w500,
            color: colors.text,
          ),
        ),
      ],
    );
  }

  Widget _detail(BuildContext context, TrainingProgram program) {
    final colors = context.gym;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${program.category.toUpperCase()} · STRENGTH PROGRAM',
          style: GymTypography.display(
            fontSize: 9,
            fontWeight: FontWeight.w600,
            color: colors.accent,
            letterSpacing: 1.44,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          program.name,
          style: GymTypography.display(
            fontSize: 35,
            fontWeight: FontWeight.w700,
            color: colors.text,
            height: 1,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          height: 176,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: colors.accent.withValues(alpha: .24)),
          ),
          child: _programArt(context, program),
        ),
        const SizedBox(height: 15),
        Text(
          program.description,
          style: GymTypography.body(
            fontSize: 12,
            color: colors.muted,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 17),
        Row(
          children: [
            Expanded(
              child: _statTile(
                context,
                Icons.access_time_outlined,
                '${program.minutes}',
                'min',
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: _statTile(
                context,
                null,
                '${program.moves.length}',
                'moves',
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          'YOUR MAIN LIFTS',
          style: GymTypography.display(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: colors.muted,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < program.moves.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: _moveRow(context, i, program.moves[i]),
          ),
        const SizedBox(height: 10),
        _primaryButton(
          context,
          'USE THIS WORKOUT',
          () => widget.onStart(program),
        ),
        if (program.versionId != null) ...[
          const SizedBox(height: 8),
          _primaryButton(context, 'EDIT PROGRAM', () => widget.onEdit(program)),
        ],
        const SizedBox(height: 9),
        Center(
          child: Text(
            'Loads this program into your current workout session.',
            style: GymTypography.body(fontSize: 9, color: colors.muted),
          ),
        ),
      ],
    );
  }

  Widget _statTile(
    BuildContext context,
    IconData? icon,
    String value,
    String unit,
  ) {
    final colors = context.gym;
    return Container(
      height: 66,
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.hairline),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null)
            Icon(icon, size: 17, color: colors.accent)
          else
            SizedBox.square(
              dimension: 17,
              child: CustomPaint(painter: _DumbbellPainter(colors.accent)),
            ),
          const SizedBox(width: 5),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: GymTypography.display(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colors.text,
                  height: 1,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                unit,
                style: GymTypography.body(
                  fontSize: 9,
                  color: colors.muted,
                  height: 1,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _moveRow(BuildContext context, int index, String move) {
    final colors = context.gym;
    return InkWell(
      onTap: () => _showFromTop(() => _movement = move),
      borderRadius: BorderRadius.circular(13),
      child: Container(
        constraints: const BoxConstraints(minHeight: 53),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: colors.hairline),
        ),
        child: Row(
          children: [
            Text(
              '${index + 1}'.padLeft(2, '0'),
              style: GymTypography.display(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: colors.accent,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                move,
                style: GymTypography.display(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.text,
                ),
              ),
            ),
            Text(
              'History',
              style: GymTypography.body(fontSize: 9, color: colors.muted),
            ),
            const SizedBox(width: 10),
            Icon(Icons.arrow_forward, size: 16, color: colors.accent),
          ],
        ),
      ),
    );
  }

  Widget _history(
    BuildContext context,
    TrainingProgram program,
    String movement,
  ) {
    final colors = context.gym;
    final exerciseIndex = program.moves.indexOf(movement);
    final exerciseId = exerciseIndex < 0
        ? ''
        : program.exerciseIds[exerciseIndex];
    final history = <MovementRecord>[
      for (final workout in widget.history)
        for (final raw in (workout['sets'] as List? ?? []))
          if ((raw as Map)['exerciseId'] == exerciseId)
            MovementRecord(
              (workout['performedAtUtc'] as String).split('T').first,
              formatSetLoad(
                (raw['loadKg'] as num?)?.toDouble(),
                imperial: widget.imperial,
              ),
              raw['repetitions'] as int,
            ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 86,
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: colors.accent.withValues(alpha: .09),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.accent.withValues(alpha: .25)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.accent,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.trending_up,
                  size: 18,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'RECENT PROGRESS',
                      style: GymTypography.display(
                        fontSize: 8,
                        color: colors.muted,
                        letterSpacing: .8,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      history.isEmpty
                          ? 'No recorded sets'
                          : history.first.weight,
                      style: GymTypography.display(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: colors.text,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '',
                style: GymTypography.display(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colors.green,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'LIFT HISTORY',
          style: GymTypography.display(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: colors.muted,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < history.length; i++)
          Container(
            height: 62,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 13),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.hairline),
            ),
            child: Row(
              children: [
                Text(
                  '${i + 1}'.padLeft(2, '0'),
                  style: GymTypography.display(
                    fontSize: 11,
                    color: colors.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        history[i].weight,
                        style: GymTypography.display(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: colors.text,
                        ),
                      ),
                      Text(
                        '${history[i].reps} reps',
                        style: GymTypography.body(
                          fontSize: 9,
                          color: colors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  history[i].date,
                  style: GymTypography.body(fontSize: 9, color: colors.muted),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _primaryButton(BuildContext context, String text, VoidCallback onTap) {
    final colors = context.gym;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.accent,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(
              color: colors.accent.withValues(alpha: .3),
              blurRadius: 20,
            ),
          ],
        ),
        child: Text(
          text,
          style: GymTypography.display(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: 1.44,
          ),
        ),
      ),
    );
  }
}

/// The thin diagonal weights reproduce the Lucide Dumbbell used by the reference.
class _DumbbellPainter extends CustomPainter {
  const _DumbbellPainter(this.color, {this.glow = false});
  final Color color;
  final bool glow;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-math.pi / 4);
    final scale = size.shortestSide / 76;
    canvas.scale(scale);
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-22, -4, 44, 8),
          const Radius.circular(2),
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-29, -17, 9, 34),
          const Radius.circular(3),
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(20, -17, 9, 34),
          const Radius.circular(3),
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-35, -11, 5, 22),
          const Radius.circular(2),
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(30, -11, 5, 22),
          const Radius.circular(2),
        ),
      );
    if (glow) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: .5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DumbbellPainter old) =>
      old.color != color || old.glow != glow;
}
