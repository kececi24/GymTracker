import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../shared/widgets/gymvia/gymvia_card.dart';
import '../../../../shared/widgets/gymvia/gymvia_segmented_pill.dart';
import '../../../../shared/widgets/gymvia/tactile_pressable.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../domain/transformation_photo.dart';
import 'transformation_photo_formatter.dart';

typedef TransformationPhotoEdit =
    TransformationPhoto Function(TransformationPhoto current);

/// Redesigned inline Quick Check-In Panel (`04_editor_sheet_after.png`)
/// featuring an inline Before/After switcher, Gallery + Camera photo actions,
/// 1-tap Date presets (`Today / -1 wk / -1 mo / ±7d` + calendar picker), and
/// dual `− / +` tactile steppers paired with exact `TextFormField` inputs
/// (preserving `ValueKey('${slot.pose}-${slot.index}-$field')`).
class TransformationPhotoEditor extends StatelessWidget {
  const TransformationPhotoEditor({
    required this.slot,
    required this.photo,
    required this.onClose,
    required this.onSwitchSlot,
    required this.onPickImage,
    required this.onEdit,
    required this.onError,
    this.imperial = false,
    super.key,
  });

  final TransformationPhotoSlot slot;
  final TransformationPhoto photo;
  final VoidCallback onClose;
  final ValueChanged<int> onSwitchSlot;
  final ValueChanged<ImageSource> onPickImage;
  final ValueChanged<TransformationPhotoEdit> onEdit;
  final ValueChanged<String> onError;
  final bool imperial;

  void _nudgeDate(int deltaDays) {
    HapticFeedback.selectionClick();
    onEdit(
      (current) =>
          current.copyWith(date: current.date.add(Duration(days: deltaDays))),
    );
  }

  void _setRelativeDate(int daysAgo) {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    final target = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: daysAgo));
    onEdit((current) => current.copyWith(date: target));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gym;
    final unit = weightUnit(imperial: imperial);
    final bytes = photo.imageBytes;

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GymViaCard(
        key: const Key('transformation-quick-checkin'),
        highlighted: true,
        radius: 22,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header row: inline Before / After switcher + Close
            Row(
              children: [
                Expanded(
                  child: GymViaSegmentedPill<int>(
                    expand: true,
                    height: 40,
                    fontSize: 12,
                    style: GymViaPillStyle.softTinted,
                    selected: slot.index,
                    onSelected: onSwitchSlot,
                    options: const [
                      GymViaPillOption(
                        value: 0,
                        label: 'Before',
                        key: Key('checkin-slot-before'),
                      ),
                      GymViaPillOption(
                        value: 1,
                        label: 'After',
                        key: Key('checkin-slot-after'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Close editor',
                  onPressed: onClose,
                  icon: Icon(Icons.close_rounded, color: c.muted),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Photo thumbnail + Gallery / Camera 1-tap actions
            Row(
              children: [
                Container(
                  width: 52,
                  height: 62,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.accentHairline, width: 1.2),
                  ),
                  child: bytes != null
                      ? Image.memory(bytes, fit: BoxFit.cover)
                      : Icon(
                          Icons.add_a_photo_outlined,
                          size: 20,
                          color: c.accent,
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TactilePressable(
                    key: const Key('checkin-pick-gallery'),
                    onTap: () => onPickImage(ImageSource.gallery),
                    haptic: TactileHaptic.light,
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: c.accent,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.photo_library_outlined,
                            size: 17,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              bytes != null ? 'Replace' : 'Gallery',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TactilePressable(
                    key: const Key('checkin-pick-camera'),
                    onTap: () => onPickImage(ImageSource.camera),
                    haptic: TactileHaptic.light,
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.accentHairline, width: 1.2),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.photo_camera_outlined,
                            size: 17,
                            color: c.accent,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Camera',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: c.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // Fast Date row: -7d | Date Picker | +7d + quick presets
            _SectionLabel(label: 'CHECK-IN DATE'),
            const SizedBox(height: 6),
            Row(
              children: [
                _MiniStepPill(
                  key: const Key('checkin-date-minus-7d'),
                  label: '-7d',
                  onTap: () => _nudgeDate(-7),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TactilePressable(
                    key: const Key('checkin-date-picker'),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: photo.date,
                        firstDate: DateTime(1900),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        onEdit((current) => current.copyWith(date: picked));
                      }
                    },
                    haptic: TactileHaptic.selection,
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.hairline, width: 1.2),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 14,
                            color: c.accent,
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              formatShortPhotoDate(photo.date),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: c.text,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _MiniStepPill(
                  key: const Key('checkin-date-plus-7d'),
                  label: '+7d',
                  onTap: () => _nudgeDate(7),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _DatePresetChip(
                  key: const Key('checkin-date-today'),
                  label: 'Today',
                  onTap: () => _setRelativeDate(0),
                ),
                _DatePresetChip(
                  key: const Key('checkin-date-1w'),
                  label: '1 wk ago',
                  onTap: () => _setRelativeDate(7),
                ),
                _DatePresetChip(
                  key: const Key('checkin-date-1m'),
                  label: '1 mo ago',
                  onTap: () => _setRelativeDate(30),
                ),
                _DatePresetChip(
                  key: const Key('checkin-date-3m'),
                  label: '3 mo ago',
                  onTap: () => _setRelativeDate(90),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // Weight dual stepper + exact input
            _MetricStepperRow(
              slot: slot,
              field: 'weight',
              label: 'WEIGHT ($unit)',
              value: photo.weight,
              max: 500,
              step: imperial ? 1.0 : 0.5,
              imperial: imperial,
              onEdit: onEdit,
              onError: onError,
            ),
            const SizedBox(height: 10),
            // Body Fat % dual stepper + exact input
            _MetricStepperRow(
              slot: slot,
              field: 'fat',
              label: 'BODY FAT (%)',
              value: photo.fat,
              max: 100,
              step: 0.5,
              imperial: imperial,
              onEdit: onEdit,
              onError: onError,
            ),
            const SizedBox(height: 10),
            // Personal score dual stepper + exact input
            _MetricStepperRow(
              slot: slot,
              field: 'score',
              label: 'PERSONAL SCORE (0-100)',
              value: photo.score.toDouble(),
              max: 100,
              step: 1.0,
              imperial: imperial,
              onEdit: onEdit,
              onError: onError,
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 10,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.9,
        color: context.gym.muted,
      ),
    );
  }
}

class _MiniStepPill extends StatelessWidget {
  const _MiniStepPill({
    required this.label,
    required this.onTap,
    super.key,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gym;
    return TactilePressable(
      onTap: onTap,
      haptic: TactileHaptic.selection,
      child: Container(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.accentSoft,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.accentHairline, width: 1.2),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: c.text,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class _DatePresetChip extends StatelessWidget {
  const _DatePresetChip({
    required this.label,
    required this.onTap,
    super.key,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gym;
    return TactilePressable(
      onTap: onTap,
      haptic: TactileHaptic.selection,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: c.fill,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: c.hairline),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: c.text,
          ),
        ),
      ),
    );
  }
}

/// Dual stepper + exact `TextFormField` keeping exact `ValueKey` contract
/// (`${slot.pose}-${slot.index}-$field`, or `-lb` for imperial weight).
class _MetricStepperRow extends StatefulWidget {
  const _MetricStepperRow({
    required this.slot,
    required this.field,
    required this.label,
    required this.value,
    required this.max,
    required this.step,
    required this.imperial,
    required this.onEdit,
    required this.onError,
  });

  final TransformationPhotoSlot slot;
  final String field;
  final String label;
  final double value;
  final double max;
  final double step;
  final bool imperial;
  final ValueChanged<TransformationPhotoEdit> onEdit;
  final ValueChanged<String> onError;

  @override
  State<_MetricStepperRow> createState() => _MetricStepperRowState();
}

class _MetricStepperRowState extends State<_MetricStepperRow> {
  late final TextEditingController _controller = TextEditingController(
    text: _formattedDisplay(widget.value),
  );

  bool get _isWeight => widget.field == 'weight';

  String _formattedDisplay(double rawValue) {
    if (rawValue == 0) return '';
    return _isWeight
        ? formatWeightInput(rawValue, imperial: widget.imperial)
        : formatPhotoNumber(rawValue);
  }

  double _currentDisplayValue() {
    if (widget.value == 0) return 0;
    return _isWeight
        ? weightForDisplay(widget.value, imperial: widget.imperial)
        : widget.value;
  }

  double _displayMax() {
    final text = _isWeight
        ? formatWeightInput(widget.max, imperial: widget.imperial)
        : '${widget.max.toInt()}';
    return double.parse(text);
  }

  @override
  void didUpdateWidget(covariant _MetricStepperRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.slot != widget.slot ||
        oldWidget.value != widget.value ||
        oldWidget.imperial != widget.imperial) {
      final nextText = _formattedDisplay(widget.value);
      if (_controller.text != nextText) {
        _controller.text = nextText;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _commitDisplayValue(double parsed) {
    widget.onEdit(
      (current) => switch (widget.field) {
        'weight' => current.copyWith(
          weight: roundWeightToStoragePrecision(
            weightFromDisplay(parsed, imperial: widget.imperial),
          ),
        ),
        'fat' => current.copyWith(
          fat: double.parse(parsed.toStringAsFixed(1)),
        ),
        _ => current.copyWith(score: parsed.round()),
      },
    );
  }

  void _stepBy(double delta) {
    HapticFeedback.selectionClick();
    final maxVal = _displayMax();
    final current = _currentDisplayValue();
    final seed = current == 0 && delta > 0
        ? switch (widget.field) {
            'weight' => widget.imperial ? 165.0 : 75.0,
            'fat' => 16.0,
            _ => 80.0,
          }
        : current + delta;
    final clamped = seed.clamp(0.0, maxVal);
    _commitDisplayValue(clamped);
  }

  void _onSubmitted(String input) {
    final text = input.trim();
    final displayText = _formattedDisplay(widget.value);
    if (text == displayText) return;
    final parsed = text.isEmpty ? 0.0 : double.tryParse(text);
    final displayMaxText = _isWeight
        ? formatWeightInput(widget.max, imperial: widget.imperial)
        : '${widget.max.toInt()}';
    final maxVal = double.parse(displayMaxText);
    if (parsed == null || !parsed.isFinite || parsed < 0 || parsed > maxVal) {
      final unit = _isWeight
          ? ' ${weightUnit(imperial: widget.imperial)}'
          : '';
      widget.onError('Enter a value between 0 and $displayMaxText$unit.');
      return;
    }
    _commitDisplayValue(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gym;
    final fieldKey = _isWeight && widget.imperial
        ? ValueKey('${widget.slot.pose}-${widget.slot.index}-${widget.field}-lb')
        : ValueKey('${widget.slot.pose}-${widget.slot.index}-${widget.field}');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel(label: widget.label),
        const SizedBox(height: 5),
        Row(
          children: [
            _MiniStepPill(
              key: ValueKey('checkin-step-minus-${widget.field}'),
              label: '−',
              onTap: () => _stepBy(-widget.step),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: TextFormField(
                  key: fieldKey,
                  controller: _controller,
                  textAlign: TextAlign.center,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: c.text,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: InputDecoration(
                    hintText: '—',
                    hintStyle: TextStyle(color: c.muted),
                    filled: true,
                    fillColor: c.surface,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: c.hairline, width: 1.2),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: c.accent, width: 1.5),
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onFieldSubmitted: _onSubmitted,
                ),
              ),
            ),
            const SizedBox(width: 6),
            _MiniStepPill(
              key: ValueKey('checkin-step-plus-${widget.field}'),
              label: '+',
              onTap: () => _stepBy(widget.step),
            ),
          ],
        ),
      ],
    );
  }
}
