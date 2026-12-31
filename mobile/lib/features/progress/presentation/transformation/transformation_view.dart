import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../shared/widgets/gymvia/tactile_pressable.dart';
import '../../../profile/presentation/unit_preference.dart';
import '../../data/transformation_photo_repository.dart';
import '../../domain/transformation_photo.dart';
import 'studio_route_owner.dart';
import 'transformation_delta_scorecard.dart';
import 'transformation_photo_comparison.dart';
import 'transformation_photo_editor.dart';
import 'transformation_photo_formatter.dart';
import 'transformation_share_poster_sheet.dart';

class TransformationView extends ConsumerStatefulWidget {
  const TransformationView({
    this.sliderView,
    this.onSliderViewChanged,
    super.key,
  });

  /// Controlled by [ProgressScreen] when mounted inside the single-row top bar
  /// (`[ PROGRESS | TRANSFORMATION ]  [ Side | Reveal ]`); falls back to local
  /// state when rendered standalone in widget tests.
  final bool? sliderView;
  final ValueChanged<bool>? onSliderViewChanged;

  @override
  ConsumerState<TransformationView> createState() => _TransformationViewState();
}

enum _PhotoLoad { loading, ready, failed }

class _TransformationViewState extends ConsumerState<TransformationView> {
  /// 4 sleek pose pills matching `01_side_by_side_front.png` while preserving
  /// canonical backend `slot.pose` keys for account photo sync.
  static const _poses = <({String key, String label})>[
    (key: 'Front', label: 'Front'),
    (key: 'Back', label: 'Back'),
    (key: 'Left Side', label: 'Side'),
    (key: 'Front Flexed', label: 'Flexed'),
  ];

  final _routes = StudioRouteOwner();
  final _sheetNotifier = ValueNotifier<int>(0);
  Map<TransformationPhotoSlot, TransformationPhoto> _photos = {};
  var _photoLoad = _PhotoLoad.loading;
  final _failedSlots = <TransformationPhotoSlot>{};
  final _saves = <TransformationPhotoSlot, Future<bool>>{};

  String _pose = 'Front';
  String _notice = '';
  bool _latestFirst = false;
  bool _localSliderView = false;
  bool _aligned = false;
  TransformationLighting _lighting = TransformationLighting.natural;
  bool _showTips = false;
  double _split = 50;
  int _gimoFlexSignal = 0;

  @override
  void dispose() {
    _routes.dispose();
    _sheetNotifier.dispose();
    super.dispose();
  }

  void _notifySheet() {
    if (mounted) _sheetNotifier.value++;
  }

  bool get _sliderView => widget.sliderView ?? _localSliderView;

  void _setSliderView(bool value) {
    if (widget.onSliderViewChanged != null) {
      widget.onSliderViewChanged!(value);
    } else {
      setState(() => _localSliderView = value);
    }
  }

  String get _poseLabel => _poses
      .firstWhere((item) => item.key == _pose, orElse: () => _poses.first)
      .label;

  List<TransformationPhoto> get _pair => [
    for (var index = 0; index < 2; index++)
      _photoAt((pose: _pose, index: index)),
  ];

  TransformationPhoto _photoAt(TransformationPhotoSlot slot) =>
      _photos[slot] ?? TransformationPhoto.empty();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final photos = await ref
          .read(transformationPhotoRepositoryProvider)
          .load();
      if (!mounted) return;
      setState(() {
        _photos = Map.of(photos);
        _photoLoad = _PhotoLoad.ready;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _photoLoad = _PhotoLoad.failed);
      }
    }
  }

  Future<void> _update(
    TransformationPhotoSlot slot,
    TransformationPhoto photo,
  ) async {
    final before = _photoAt((pose: slot.pose, index: 0));
    final after = slot.index == 1
        ? photo
        : _photoAt((pose: slot.pose, index: 1));
    final shouldCelebrate =
        photo.imageBytes != _photoAt(slot).imageBytes ||
        (before.fat > 0 && after.fat > 0 && after.fat < before.fat) ||
        (before.score > 0 && after.score > 0 && after.score > before.score);

    setState(() {
      _photos[slot] = photo;
      _failedSlots.remove(slot);
      _notice = 'Syncing changes...';
      if (shouldCelebrate) _gimoFlexSignal++;
    });
    _notifySheet();

    final save = _save(slot, photo);
    _saves[slot] = save;
    final succeeded = await save;
    if (!mounted || _saves[slot] != save) return;
    setState(() {
      _saves.remove(slot);
      if (!succeeded) _failedSlots.add(slot);
      _notice = 'Syncing changes...';
      if (_saves.isEmpty) {
        _notice = _failedSlots.isEmpty
            ? 'Changes synced to your account.'
            : 'Could not sync changes.';
      }
    });
    _notifySheet();
  }

  Future<bool> _save(
    TransformationPhotoSlot slot,
    TransformationPhoto photo,
  ) async {
    try {
      await ref.read(transformationPhotoRepositoryProvider).save(slot, photo);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _retry() async {
    final slots = _failedSlots.toList();
    await Future.wait([
      for (final slot in slots) _update(slot, _photos[slot]!),
    ]);
  }

  Future<void> _pickImage(
    TransformationPhotoSlot slot,
    ImageSource source,
  ) async {
    try {
      final image = await ImagePicker().pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1000,
        maxHeight: 1000,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (bytes.isEmpty || bytes.length > 1000000) {
        throw StateError('Choose an image under 1 MB.');
      }
      if (!mounted) return;
      await _update(slot, _photoAt(slot).copyWith(imageBytes: bytes));
    } catch (_) {
      if (!mounted) return;
      setState(() => _notice = 'This image could not be added.');
      _notifySheet();
    }
  }

  Future<void> _clearImage(TransformationPhotoSlot slot) async {
    final current = _photoAt(slot);
    final cleared = TransformationPhoto(
      date: current.date,
      weight: current.weight,
      fat: current.fat,
      score: current.score,
      imageBytes: null,
      // Clear removes the image, not the dated check-in persisted by PUT.
      isSaved: current.isSaved,
    );
    await _update(slot, cleared);
  }

  Future<void> _openSharePoster() async {
    HapticFeedback.lightImpact();
    final notice = await showTransformationSharePosterSheet(
      context,
      routes: _routes,
      pair: _pair,
      poseLabel: _poseLabel,
      imperial: ref.read(useImperialUnitsProvider),
      latestFirst: _latestFirst,
      aligned: _aligned,
      lighting: _lighting,
    );
    if (!mounted || notice == null) return;
    setState(() => _notice = notice);
  }

  Future<void> _openCheckInSheet(int initialIndex) async {
    var activeIndex = initialIndex;
    final pose = _pose;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (routeContext) => _routes.guard(
        routeContext,
        StatefulBuilder(
          builder: (sheetContext, setSheetState) => ValueListenableBuilder<int>(
            valueListenable: _sheetNotifier,
            builder: (sheetContext, _, _) {
              if (!_routes.active) return const SizedBox.shrink();
              final slot = (pose: pose, index: activeIndex);
              return TransformationPhotoEditor(
                routes: _routes,
                imperial: ref.read(useImperialUnitsProvider),
                slot: slot,
                photo: _photoAt(slot),
                statusNotice: _notice,
                onRetrySync: _failedSlots.isNotEmpty
                    ? () => unawaited(_retry())
                    : null,
                onClose: () => Navigator.of(sheetContext).pop(),
                onSwitchSlot: (nextIndex) =>
                    setSheetState(() => activeIndex = nextIndex),
                onPickImage: (source) => unawaited(_pickImage(slot, source)),
                onClearImage: () => unawaited(_clearImage(slot)),
                onEdit: (edit) {
                  if (mounted) unawaited(_update(slot, edit(_photoAt(slot))));
                },
                onError: (notice) {
                  if (!mounted) return;
                  setState(() => _notice = notice);
                  _notifySheet();
                },
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final imperial = ref.watch(useImperialUnitsProvider);
    final c = context.gym;
    // A save replaces the entire server record (including its image). Never
    // allow an empty placeholder to become the source of a PUT while GET is
    // outstanding or failed.
    if (_photoLoad != _PhotoLoad.ready) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: _photoLoad == _PhotoLoad.loading
            ? const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Loading transformation photos',
                ),
              )
            : Column(
                children: [
                  const Text('Could not load photos.'),
                  TextButton.icon(
                    onPressed: () {
                      if (_photoLoad != _PhotoLoad.failed) return;
                      setState(() => _photoLoad = _PhotoLoad.loading);
                      unawaited(_load());
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Retry loading photos'),
                  ),
                ],
              ),
      );
    }
    final pair = _pair;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Row 2: Exact 32dp 4-Pose Capsules (Front · Back · Side · Flexed)
        Row(
          children: [
            for (var i = 0; i < _poses.length; i++) ...[
              if (i > 0) const SizedBox(width: 7),
              Expanded(
                child: _PosePill(
                  key: ValueKey('transformation-pose-${_poses[i].key}'),
                  label: _poses[i].label,
                  active: _pose == _poses[i].key,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _pose = _poses[i].key);
                  },
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 11),
        // Row 3: 310dp Hero Comparison Stage (Side-by-Side or Curtain Reveal)
        TransformationPhotoComparison(
          imperial: imperial,
          photos: pair,
          pose: _pose,
          latestFirst: _latestFirst,
          showSlider: _sliderView,
          aligned: _aligned,
          split: _split,
          lighting: _lighting,
          onSplitChanged: (value) => setState(() => _split = value),
          onSwapOrder: () => setState(() => _latestFirst = !_latestFirst),
          onEdit: (index) => unawaited(_openCheckInSheet(index)),
        ),
        const SizedBox(height: 11),
        // Row 4: White Delta Scorecard Card (ABOVE the 4-action toolbar!)
        TransformationDeltaScorecard(
          pair: pair,
          imperial: imperial,
          gimoFlexSignal: _gimoFlexSignal,
          showTips: _showTips,
          onTapGimo: () => setState(() => _gimoFlexSignal++),
          onToggleTips: () => setState(() => _showTips = !_showTips),
        ),
        const SizedBox(height: 10),
        // Row 5: 4-Action Bottom Studio Toolbar (3 white cards + SOLID accent Share CTA)
        Row(
          children: [
            _StudioToolButton(
              key: const Key('transformation-tool-reveal'),
              label: 'Reveal',
              icon: Icons.compare_rounded,
              active: _sliderView,
              onTap: () => _setSliderView(!_sliderView),
            ),
            const SizedBox(width: 8),
            _StudioToolButton(
              key: const Key('transformation-tool-align'),
              label: 'Align',
              icon: Icons.grid_on_rounded,
              active: _aligned,
              onTap: () => setState(() => _aligned = !_aligned),
            ),
            const SizedBox(width: 8),
            _StudioToolButton(
              key: const Key('transformation-tool-lighting'),
              label: _lighting.label,
              icon: Icons.wb_sunny_outlined,
              active: _lighting.isEnhanced,
              onTap: () => setState(() => _lighting = _lighting.next),
            ),
            const SizedBox(width: 8),
            _StudioToolButton(
              key: const Key('transformation-tool-share'),
              label: 'Share',
              icon: Icons.ios_share_rounded,
              active: false,
              solidPrimary: true,
              onTap: _openSharePoster,
            ),
          ],
        ),
        // Offline Retry & Sync Notice
        if (_failedSlots.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _retry,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Retry sync'),
              ),
            ),
          ),
        if (_notice.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(
              _notice,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11.5,
                height: 1.35,
                color: c.muted,
              ),
            ),
          ),
      ],
    );
  }
}

/// Exact `32dp` visual pose capsule matching `01_side_by_side_front.png`:
/// white inactive pill -> soft `accentSoft` fill + `1.5px` `accent` border + dark bold ink active.
class _PosePill extends StatelessWidget {
  const _PosePill({
    required this.label,
    required this.active,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gym;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return TactilePressable(
      onTap: onTap,
      haptic: TactileHaptic.selection,
      semanticLabel: '$label pose',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: kGymViaEaseOut,
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? c.accentSoft : (isDark ? c.card : Colors.white),
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
            color: active ? c.accent : c.hairline,
            width: active ? 1.5 : 1.1,
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: active ? c.text : c.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _StudioToolButton extends StatelessWidget {
  const _StudioToolButton({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
    this.solidPrimary = false,
    super.key,
  });

  final String label;
  final IconData icon;
  final bool active;
  final bool solidPrimary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gym;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Color bg;
    final Color border;
    final Color iconColor;
    final Color labelColor;

    if (solidPrimary) {
      bg = c.accent;
      border = c.accent;
      iconColor = Colors.white;
      labelColor = Colors.white;
    } else if (active) {
      bg = c.accentSoft;
      border = c.accent;
      iconColor = c.accent;
      labelColor = c.text;
    } else {
      bg = isDark ? c.card : Colors.white;
      border = c.hairline;
      iconColor = c.text;
      labelColor = c.text;
    }

    return Expanded(
      child: TactilePressable(
        onTap: onTap,
        haptic: solidPrimary ? TactileHaptic.medium : TactileHaptic.selection,
        semanticLabel: label,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: kGymViaEaseOut,
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: active ? 1.5 : 1.1),
            boxShadow: !isDark
                ? [
                    BoxShadow(
                      color: solidPrimary
                          ? c.accent.withValues(alpha: 0.25)
                          : const Color(0xFF11161A).withValues(alpha: 0.05),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 19, color: iconColor),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: labelColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
