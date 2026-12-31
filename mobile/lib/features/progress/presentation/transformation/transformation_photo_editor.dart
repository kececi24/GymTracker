import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../shared/widgets/gymvia/gymvia_segmented_pill.dart';
import '../../../../shared/widgets/gymvia/tactile_pressable.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../domain/transformation_photo.dart';
import 'studio_route_owner.dart';
import 'transformation_photo_formatter.dart';

typedef TransformationPhotoEdit = TransformationPhoto Function(
  TransformationPhoto current,
);

typedef _FieldDraft = ({String? error, TransformationPhotoEdit? edit});

/// Validate every field before applying any edit. One check-in submission is
/// one write, to the slot that was active when the user entered the values.
bool _applyDrafts(
  Iterable<_FieldDraft> drafts,
  ValueChanged<TransformationPhotoEdit> onEdit,
  ValueChanged<String> onError,
) {
  final edits = <TransformationPhotoEdit>[];
  for (final draft in drafts) {
    if (draft.error case final error?) {
      onError(error);
      return false;
    }
    if (draft.edit case final edit?) edits.add(edit);
  }
  if (edits.isNotEmpty) {
    onEdit((current) => edits.fold(current, (photo, edit) => edit(photo)));
  }
  return true;
}

/// Pixel-faithful Quick Check-In Panel matching `04_editor_sheet_after.png`:
///   - Top drag handle + `Before/After Check-In` + `[ Before | After ]` pill + `X`
///   - Wide `Upload / Replace Photo` pill + soft rose `Clear` pill
///   - Bordered Date card (`-1 wk | Date | +1 wk` + 3 equal quick preset pills)
///   - 2-column side-by-side Weight (neutral) & Body Fat % (theme-tinted) cards
///     with editable inputs (preserving `ValueKey('${slot.pose}-${slot.index}-$field')`)
///     and `- 0.5 / + 0.5` stepper pills
///   - Compact `Self-Score (optional)` row (`- | [88]/100 | +`)
///   - Full-width solid accent `Done · See Differences  ✓` primary button.
class TransformationPhotoEditor extends StatelessWidget {
  const TransformationPhotoEditor({
    required this.routes,
    required this.slot,
    required this.photo,
    required this.onClose,
    required this.onSwitchSlot,
    required this.onPickImage,
    required this.onClearImage,
    required this.onEdit,
    required this.onError,
    this.imperial = false,
    this.statusNotice,
    this.onRetrySync,
    super.key,
  });

  final StudioRouteOwner routes;
  final TransformationPhotoSlot slot;
  final TransformationPhoto photo;
  final VoidCallback onClose;
  final ValueChanged<int> onSwitchSlot;
  final ValueChanged<ImageSource> onPickImage;
  final VoidCallback onClearImage;
  final ValueChanged<TransformationPhotoEdit> onEdit;
  final ValueChanged<String> onError;
  final bool imperial;
  final String? statusNotice;
  final VoidCallback? onRetrySync;

  static final _firstDate = DateTime(1900);
  static final _lastDate = DateTime(2100);

  DateTime _pickerDate(DateTime value) {
    final day = DateUtils.dateOnly(value.toLocal());
    if (day.isBefore(_firstDate)) return _firstDate;
    if (day.isAfter(_lastDate)) return _lastDate;
    return day;
  }

  void _nudgeDate(int deltaDays) {
    final next = _pickerDate(
      DateUtils.addDaysToDate(_pickerDate(photo.date), deltaDays),
    );
    if (DateUtils.isSameDay(next, photo.date.toLocal())) return;
    onEdit((current) => current.copyWith(date: next));
  }

  void _setRelativeDate(int daysAgo) {
    final target = _pickerDate(
      DateUtils.addDaysToDate(DateTime.now(), -daysAgo),
    );
    onEdit((current) => current.copyWith(date: target));
  }

  Future<void> _chooseImageSource(BuildContext context) async {
    final c = context.gym;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: c.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => routes.guard(
        ctx,
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.hairline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: Icon(Icons.photo_library_outlined, color: c.accent),
                  title: Text(
                    'Choose from Gallery',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                      color: c.text,
                    ),
                  ),
                  onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
                ),
                ListTile(
                  leading: Icon(Icons.photo_camera_outlined, color: c.accent),
                  title: Text(
                    'Take a Photo',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                      color: c.text,
                    ),
                  ),
                  onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (routes.active && source != null) onPickImage(source);
  }

  @override
  Widget build(BuildContext context) =>
      Form(child: Builder(builder: _buildForm));

  Widget _buildForm(BuildContext context) {
    final drafts = <_FieldDraft>[];
    bool submit() {
      drafts.clear();
      Form.of(context).save();
      return _applyDrafts(drafts, onEdit, onError);
    }

    final c = context.gym;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final unit = weightUnit(imperial: imperial);
    final isAfter = slot.index == 1;

    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        key: const Key('transformation-quick-checkin'),
        decoration: BoxDecoration(
          color: isDark ? c.card : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: c.hairline, width: 1.2)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 24,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top drag handle bar
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.hairline,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Header: "After Check-In" + [Before | After] pill + circular X
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isAfter ? 'After Check-In' : 'Before Check-In',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 17.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.4,
                          color: c.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GymViaSegmentedPill<int>(
                      height: 34,
                      fontSize: 11.5,
                      horizontalPadding: 11,
                      style: GymViaPillStyle.solidAccent,
                      selected: slot.index,
                      onSelected: (index) {
                        if (index != slot.index && submit()) {
                          onSwitchSlot(index);
                        }
                      },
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
                    const SizedBox(width: 6),
                    TactilePressable(
                      onTap: onClose,
                      haptic: TactileHaptic.selection,
                      semanticLabel: 'Close editor',
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: isDark ? c.surface : const Color(0xFFF3F6F8),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 17,
                          color: c.muted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Photo Row: Upload / Replace Photo + soft rose Clear button
                Row(
                  children: [
                    Expanded(
                      flex: 7,
                      child: TactilePressable(
                        key: const Key('checkin-pick-gallery'),
                        onTap: () => _chooseImageSource(context),
                        haptic: TactileHaptic.light,
                        child: Container(
                          height: 46,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: c.accentSoft,
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: c.accent, width: 1.4),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.photo_camera_outlined,
                                size: 18,
                                color: isDark ? c.accentBright : c.accentDeep,
                              ),
                              const SizedBox(width: 7),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    'Upload / Replace Photo',
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: isDark
                                          ? c.accentBright
                                          : c.accentDeep,
                                    ),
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
                      flex: 3,
                      child: TactilePressable(
                        key: const Key('checkin-clear-photo'),
                        enabled: photo.imageBytes != null,
                        onTap: onClearImage,
                        haptic: TactileHaptic.selection,
                        child: Container(
                          height: 46,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFFE11D48)
                                      .withValues(alpha: 0.14)
                                : const Color(0xFFFFF0F2),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFFE11D48)
                                        .withValues(alpha: 0.4)
                                  : const Color(0xFFFBCFD6),
                              width: 1.2,
                            ),
                          ),
                          child: Text(
                            'Clear',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? const Color(0xFFFDA4AF)
                                  : const Color(0xFFC92A3E),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 11),
                // Date Card (-1 wk | Date | +1 wk + 3 quick presets)
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark ? c.surface : const Color(0xFFFAFCFB),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: c.hairline, width: 1.1),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          _WhiteSmallPill(
                            key: const Key('checkin-date-minus-7d'),
                            label: '-1 wk',
                            onTap: () => _nudgeDate(-7),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TactilePressable(
                              key: const Key('checkin-date-picker'),
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  builder: (ctx, child) =>
                                      routes.guard(ctx, child!),
                                  initialDate: _pickerDate(photo.date),
                                  firstDate: _firstDate,
                                  lastDate: _lastDate,
                                );
                                if (routes.active && picked != null) {
                                  onEdit(
                                    (current) => current.copyWith(date: picked),
                                  );
                                }
                              },
                              haptic: TactileHaptic.selection,
                              child: Container(
                                height: 36,
                                alignment: Alignment.center,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    formatShortPhotoDate(photo.date),
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                      color: c.text,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _WhiteSmallPill(
                            key: const Key('checkin-date-plus-7d'),
                            label: '+1 wk',
                            onTap: () => _nudgeDate(7),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _DatePresetButton(
                              key: const Key('checkin-date-1m'),
                              label: '1 mo ago',
                              onTap: () => _setRelativeDate(30),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _DatePresetButton(
                              key: const Key('checkin-date-today'),
                              label: 'Today',
                              onTap: () => _setRelativeDate(0),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _DatePresetButton(
                              key: const Key('checkin-date-3m'),
                              label: '3 mo ago',
                              onTap: () => _setRelativeDate(90),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 11),
                // 2-Column Side-by-Side Weight & Body Fat % Cards (04_editor_sheet_after.png)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _MetricCard(
                        key: ValueKey((slot, imperial, photo.weight)),
                        slot: slot,
                        field: 'weight',
                        title: isAfter ? 'AFTER WEIGHT' : 'BEFORE WEIGHT',
                        unitSuffix: ' $unit',
                        value: photo.weight,
                        max: 500,
                        step: imperial ? 1.0 : 0.5,
                        imperial: imperial,
                        tinted: false,
                        collectDraft: drafts.add,
                        onEdit: onEdit,
                        onError: onError,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MetricCard(
                        key: ValueKey((slot, photo.fat)),
                        slot: slot,
                        field: 'fat',
                        title: 'BODY FAT %',
                        unitSuffix: '%',
                        value: photo.fat,
                        max: 100,
                        step: 0.5,
                        imperial: imperial,
                        tinted: true,
                        collectDraft: drafts.add,
                        onEdit: onEdit,
                        onError: onError,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 11),
                // Compact Self-Score (optional) Strip
                _ScoreInlineRow(
                  key: ValueKey((slot, photo.score)),
                  slot: slot,
                  score: photo.score,
                  collectDraft: drafts.add,
                  onEdit: onEdit,
                  onError: onError,
                ),
                if (statusNotice != null && statusNotice!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          statusNotice!,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: c.muted,
                          ),
                        ),
                      ),
                      if (onRetrySync != null)
                        TextButton(
                          onPressed: onRetrySync,
                          child: const Text('Retry sync'),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                // Full-Width Solid Green CTA: Done · See Differences ✓
                TactilePressable(
                  key: const Key('checkin-done-cta'),
                  onTap: () {
                    if (submit()) onClose();
                  },
                  haptic: TactileHaptic.medium,
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.accent,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Done · See Differences',
                              maxLines: 1,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14.5,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 6),
                        Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WhiteSmallPill extends StatelessWidget {
  const _WhiteSmallPill({required this.label, required this.onTap, super.key});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gym;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return TactilePressable(
      onTap: onTap,
      haptic: TactileHaptic.selection,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isDark ? c.card : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.hairline, width: 1.1),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: c.text,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class _DatePresetButton extends StatelessWidget {
  const _DatePresetButton({
    required this.label,
    required this.onTap,
    super.key,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gym;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return TactilePressable(
      onTap: onTap,
      haptic: TactileHaptic.selection,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isDark ? c.card : Colors.white,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: c.hairline, width: 1.0),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: c.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricCard extends StatefulWidget {
  const _MetricCard({
    super.key,
    required this.slot,
    required this.field,
    required this.title,
    required this.unitSuffix,
    required this.value,
    required this.max,
    required this.step,
    required this.imperial,
    required this.tinted,
    required this.collectDraft,
    required this.onEdit,
    required this.onError,
  });

  final TransformationPhotoSlot slot;
  final String field;
  final String title;
  final String unitSuffix;
  final double value;
  final double max;
  final double step;
  final bool imperial;
  final bool tinted;
  final ValueChanged<_FieldDraft> collectDraft;
  final ValueChanged<TransformationPhotoEdit> onEdit;
  final ValueChanged<String> onError;

  @override
  State<_MetricCard> createState() => _MetricCardState();
}

class _MetricCardState extends State<_MetricCard> {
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
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  TransformationPhotoEdit _editValue(double parsed) =>
      (current) => _isWeight
      ? current.copyWith(
          weight: roundWeightToStoragePrecision(
            weightFromDisplay(parsed, imperial: widget.imperial),
          ),
        )
      : current.copyWith(fat: double.parse(parsed.toStringAsFixed(1)));

  _FieldDraft _draft(String? input) {
    final text = (input ?? '').trim();
    if (text == _formattedDisplay(widget.value)) {
      return (error: null, edit: null);
    }
    final parsed = text.isEmpty ? 0.0 : double.tryParse(text);
    if (parsed == null ||
        !parsed.isFinite ||
        parsed < 0 ||
        parsed > _displayMax()) {
      final limit = _isWeight
          ? weightLimitLabel(widget.max, imperial: widget.imperial)
          : '${widget.max.toInt()}';
      return (error: 'Enter a value between 0 and $limit.', edit: null);
    }
    return (error: null, edit: _editValue(parsed));
  }

  void _stepBy(double delta) {
    final text = _controller.text.trim();
    if (_draft(text).error case final error?) {
      widget.onError(error);
      return;
    }
    final current = text == _formattedDisplay(widget.value)
        ? _currentDisplayValue()
        : (double.tryParse(text) ?? 0.0);
    final seed = current == 0 && delta > 0
        ? (_isWeight ? (widget.imperial ? 165.0 : 75.0) : 16.0)
        : current + delta;
    final next = seed.clamp(0.0, _displayMax());
    final edit = _editValue(next);
    // A typed draft plus a step can return to the already persisted value.
    // In that case the field keeps its existing key and controller.
    final canonical = _isWeight
        ? roundWeightToStoragePrecision(
            weightFromDisplay(next, imperial: widget.imperial),
          )
        : double.parse(next.toStringAsFixed(1));
    _controller.text = _formattedDisplay(canonical);
    widget.onEdit(edit);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gym;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fieldKey = _isWeight && widget.imperial
        ? ValueKey(
            '${widget.slot.pose}-${widget.slot.index}-${widget.field}-lb',
          )
        : ValueKey('${widget.slot.pose}-${widget.slot.index}-${widget.field}');

    final stepLabel = formatPhotoNumber(widget.step);
    final accentInk = isDark ? c.accentBright : c.accentDeep;

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: widget.tinted
            ? c.accentSoft
            : (isDark ? c.surface : const Color(0xFFFAFCFB)),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: widget.tinted ? c.accentHairline : c.hairline,
          width: 1.2,
        ),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              widget.title,
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
                color: widget.tinted ? accentInk : c.muted,
              ),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 36,
            child: TextFormField(
              key: fieldKey,
              controller: _controller,
              textAlign: TextAlign.center,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: widget.tinted ? accentInk : c.text,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              decoration: InputDecoration(
                isDense: true,
                hintText: '—',
                suffixText: _controller.text.isEmpty ? null : widget.unitSuffix,
                suffixStyle: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: widget.tinted ? accentInk : c.muted,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 4),
              ),
              onSaved: (input) => widget.collectDraft(_draft(input)),
              onFieldSubmitted: (input) =>
                  _applyDrafts([_draft(input)], widget.onEdit, widget.onError),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TactilePressable(
                  key: ValueKey('checkin-step-minus-${widget.field}'),
                  onTap: () => _stepBy(-widget.step),
                  haptic: TactileHaptic.selection,
                  child: Container(
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isDark ? c.card : Colors.white,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: widget.tinted ? c.accentHairline : c.hairline,
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '- $stepLabel',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: widget.tinted ? accentInk : c.text,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TactilePressable(
                  key: ValueKey('checkin-step-plus-${widget.field}'),
                  onTap: () => _stepBy(widget.step),
                  haptic: TactileHaptic.selection,
                  child: Container(
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isDark ? c.card : Colors.white,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: widget.tinted ? c.accentHairline : c.hairline,
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '+ $stepLabel',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: widget.tinted ? accentInk : c.text,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ScoreInlineRow extends StatefulWidget {
  const _ScoreInlineRow({
    super.key,
    required this.slot,
    required this.score,
    required this.collectDraft,
    required this.onEdit,
    required this.onError,
  });

  final TransformationPhotoSlot slot;
  final int score;
  final ValueChanged<_FieldDraft> collectDraft;
  final ValueChanged<TransformationPhotoEdit> onEdit;
  final ValueChanged<String> onError;

  @override
  State<_ScoreInlineRow> createState() => _ScoreInlineRowState();
}

class _ScoreInlineRowState extends State<_ScoreInlineRow> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.score == 0 ? '' : '${widget.score}',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  _FieldDraft _draft(String? input) {
    final text = (input ?? '').trim();
    final parsed = text.isEmpty ? 0 : int.tryParse(text);
    if (parsed == null || parsed < 0 || parsed > 100) {
      return (error: 'Enter a value between 0 and 100.', edit: null);
    }
    if (parsed == widget.score) return (error: null, edit: null);
    return (error: null, edit: (current) => current.copyWith(score: parsed));
  }

  void _stepScore(int delta) {
    final text = _controller.text.trim();
    if (_draft(text).error case final error?) {
      widget.onError(error);
      return;
    }
    final current = int.tryParse(text) ?? 0;
    final next = (current == 0 && delta > 0 ? 80 : current + delta).clamp(
      0,
      100,
    );
    _controller.text = next == 0 ? '' : '$next';
    widget.onEdit((current) => current.copyWith(score: next));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gym;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: isDark ? c.surface : const Color(0xFFFAFCFB),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: c.hairline, width: 1.1),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Self-Score (optional)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: c.muted,
              ),
            ),
          ),
          TactilePressable(
            key: const ValueKey('checkin-step-minus-score'),
            onTap: () => _stepScore(-1),
            haptic: TactileHaptic.selection,
            child: Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isDark ? c.card : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.hairline),
              ),
              child: Text(
                '−',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: c.text,
                ),
              ),
            ),
          ),
          SizedBox(
            width: 44,
            child: TextFormField(
              key: ValueKey('${widget.slot.pose}-${widget.slot.index}-score'),
              controller: _controller,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: c.text,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              decoration: const InputDecoration(
                isDense: true,
                hintText: '—',
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 4),
              ),
              onSaved: (input) => widget.collectDraft(_draft(input)),
              onFieldSubmitted: (input) =>
                  _applyDrafts([_draft(input)], widget.onEdit, widget.onError),
            ),
          ),
          Text(
            '/100',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: c.muted,
            ),
          ),
          const SizedBox(width: 8),
          TactilePressable(
            key: const ValueKey('checkin-step-plus-score'),
            onTap: () => _stepScore(1),
            haptic: TactileHaptic.selection,
            child: Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isDark ? c.card : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.hairline),
              ),
              child: Text(
                '+',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: c.text,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
