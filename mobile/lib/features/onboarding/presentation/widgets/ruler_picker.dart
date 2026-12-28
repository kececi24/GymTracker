import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/gym_typography.dart';
import '../theme/onboarding_palette.dart';

/// Tactile horizontal ruler picker with major/minor tick marks, fixed center
/// accent indicator, and subtle haptic selection ticks as values pass center.
class RulerPicker extends StatefulWidget {
  const RulerPicker({
    required this.min,
    required this.max,
    required this.value,
    required this.onChanged,
    required this.semanticLabel,
    this.onChangeEnd,
    this.majorInterval = 10,
    this.midInterval = 5,
    this.tickSpacing = 12.0,
    this.majorLabelBuilder,
    this.scale = 1.0,
    super.key,
  });

  final int min;
  final int max;
  final int value;
  final ValueChanged<int> onChanged;
  final VoidCallback? onChangeEnd;
  final String semanticLabel;
  final int majorInterval;
  final int midInterval;
  final double tickSpacing;
  final String Function(int value)? majorLabelBuilder;
  final double scale;

  @override
  State<RulerPicker> createState() => _RulerPickerState();
}

class _RulerPickerState extends State<RulerPicker> {
  late ScrollController _scrollController;
  bool _syncingProgrammatically = false;
  int _lastReported = 0;

  double get _stepWidth => widget.tickSpacing * widget.scale;
  int get _itemCount => (widget.max - widget.min) + 1;

  @override
  void initState() {
    super.initState();
    _lastReported = widget.value.clamp(widget.min, widget.max);
    _scrollController = ScrollController(
      initialScrollOffset: (_lastReported - widget.min) * _stepWidth,
    );
  }

  @override
  void didUpdateWidget(covariant RulerPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    final clamped = widget.value.clamp(widget.min, widget.max);
    final rangeChanged =
        oldWidget.min != widget.min ||
        oldWidget.max != widget.max ||
        oldWidget.scale != widget.scale;
    if (rangeChanged || clamped != _lastReported) {
      _lastReported = clamped;
      final targetOffset = (clamped - widget.min) * _stepWidth;
      if (_scrollController.hasClients) {
        final diff = (_scrollController.offset - targetOffset).abs();
        if (rangeChanged || diff > _stepWidth * 0.45) {
          _syncingProgrammatically = true;
          _scrollController.jumpTo(
            targetOffset.clamp(0.0, (_itemCount - 1) * _stepWidth),
          );
          _syncingProgrammatically = false;
        }
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _handleScrollUpdate() {
    if (_syncingProgrammatically || !_scrollController.hasClients) return;
    final rawIndex = (_scrollController.offset / _stepWidth).round();
    final clampedIndex = rawIndex.clamp(0, _itemCount - 1);
    final nextValue = widget.min + clampedIndex;
    if (nextValue != _lastReported) {
      _lastReported = nextValue;
      HapticFeedback.selectionClick();
      widget.onChanged(nextValue);
    }
  }

  void _snapToNearest() {
    if (!_scrollController.hasClients) return;
    final target = (_lastReported - widget.min) * _stepWidth;
    final maxScroll = (_itemCount - 1) * _stepWidth;
    final clampedTarget = target.clamp(0.0, maxScroll);
    if ((_scrollController.offset - clampedTarget).abs() > 0.5) {
      _syncingProgrammatically = true;
      _scrollController
          .animateTo(
            clampedTarget,
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
            _syncingProgrammatically = false;
            widget.onChangeEnd?.call();
          });
    } else {
      widget.onChangeEnd?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = OnboardingPalette.of(context);
    final s = widget.scale;
    final rulerHeight = 112.0 * s;

    return Semantics(
      label: widget.semanticLabel,
      value: '${widget.value}',
      increasedValue: widget.value < widget.max ? '${widget.value + 1}' : null,
      decreasedValue: widget.value > widget.min ? '${widget.value - 1}' : null,
      onIncrease: widget.value < widget.max
          ? () {
              widget.onChanged(widget.value + 1);
              widget.onChangeEnd?.call();
            }
          : null,
      onDecrease: widget.value > widget.min
          ? () {
              widget.onChanged(widget.value - 1);
              widget.onChangeEnd?.call();
            }
          : null,
      child: Container(
        height: rulerHeight,
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(20 * s),
          border: Border.all(color: palette.border),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final sidePadding = (constraints.maxWidth / 2) - (_stepWidth / 2);
            return Stack(
              alignment: Alignment.center,
              children: [
                NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    if (notification is ScrollUpdateNotification) {
                      _handleScrollUpdate();
                    } else if (notification is ScrollEndNotification) {
                      _snapToNearest();
                    }
                    return false;
                  },
                  child: ListView.builder(
                    controller: _scrollController,
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.symmetric(
                      horizontal: sidePadding.clamp(0.0, double.infinity),
                    ),
                    itemCount: _itemCount,
                    itemExtent: _stepWidth,
                    itemBuilder: (context, index) {
                      final tickValue = widget.min + index;
                      final isMajor = tickValue % widget.majorInterval == 0;
                      final isMid =
                          !isMajor && tickValue % widget.midInterval == 0;
                      final tickHeight = isMajor
                          ? 34.0 * s
                          : isMid
                          ? 22.0 * s
                          : 13.0 * s;
                      final tickColor = isMajor
                          ? palette.text.withValues(alpha: 0.72)
                          : isMid
                          ? palette.muted.withValues(alpha: 0.65)
                          : palette.border;

                      return Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          SizedBox(
                            width: _stepWidth,
                            height: 24 * s,
                            child: isMajor
                                ? OverflowBox(
                                    minWidth: 0,
                                    maxWidth: 64 * s,
                                    minHeight: 0,
                                    maxHeight: 24 * s,
                                    alignment: Alignment.bottomCenter,
                                    child: Padding(
                                      padding: EdgeInsets.only(bottom: 6 * s),
                                      child: MediaQuery.withClampedTextScaling(
                                        maxScaleFactor: 1.25,
                                        child: Text(
                                          widget.majorLabelBuilder != null
                                              ? widget.majorLabelBuilder!(
                                                  tickValue,
                                                )
                                              : '$tickValue',
                                          maxLines: 1,
                                          softWrap: false,
                                          style: GymTypography.body(
                                            color: palette.muted,
                                            fontSize: 11 * s,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                          Container(
                            width: isMajor ? 2.0 : 1.3,
                            height: tickHeight,
                            decoration: BoxDecoration(
                              color: tickColor,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          SizedBox(height: 16 * s),
                        ],
                      );
                    },
                  ),
                ),
                // Soft edge fades so ticks appear to emerge naturally.
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 44 * s,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.horizontal(
                          left: Radius.circular(20 * s),
                        ),
                        gradient: LinearGradient(
                          colors: [
                            palette.card,
                            palette.card.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: 44 * s,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.horizontal(
                          right: Radius.circular(20 * s),
                        ),
                        gradient: LinearGradient(
                          colors: [
                            palette.card.withValues(alpha: 0),
                            palette.card,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // Fixed center indicator needle in unified accent color.
                IgnorePointer(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: EdgeInsets.only(bottom: 12 * s),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8 * s,
                            height: 8 * s,
                            decoration: BoxDecoration(
                              color: palette.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                          SizedBox(height: 2 * s),
                          Container(
                            width: 3 * s,
                            height: 44 * s,
                            decoration: BoxDecoration(
                              color: palette.accent,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
