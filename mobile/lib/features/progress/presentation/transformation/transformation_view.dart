import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../shared/widgets/gymvia/gymvia_segmented_pill.dart';
import '../../../../shared/widgets/gymvia/tactile_pressable.dart';
import '../../../profile/presentation/unit_preference.dart';
import '../../data/transformation_photo_repository.dart';
import '../../domain/transformation_photo.dart';
import 'transformation_delta_scorecard.dart';
import 'transformation_photo_comparison.dart';
import 'transformation_photo_editor.dart';
import 'transformation_photo_formatter.dart';
import 'transformation_share_poster_sheet.dart';

class TransformationView extends ConsumerStatefulWidget {
  const TransformationView({super.key});

  @override
  ConsumerState<TransformationView> createState() => _TransformationViewState();
}

class _TransformationViewState extends ConsumerState<TransformationView> {
  /// 4 sleek pose pills matching `gymvia-rive`'s Transformation Studio while
  /// preserving canonical backend `slot.pose` keys for account photo sync.
  static const _poses = <({String key, String label})>[
    (key: 'Front', label: 'Front'),
    (key: 'Back', label: 'Back'),
    (key: 'Left Side', label: 'Side'),
    (key: 'Front Flexed', label: 'Flexed'),
  ];

  Map<TransformationPhotoSlot, TransformationPhoto> _photos = {};
  final _editedSlots = <TransformationPhotoSlot>{};
  final _failedSlots = <TransformationPhotoSlot>{};
  final _saves = <TransformationPhotoSlot, Future<bool>>{};

  String _pose = 'Front';
  String _notice = '';
  bool _latestFirst = false;
  bool _sliderView = false;
  bool _aligned = false;
  TransformationLighting _lighting = TransformationLighting.natural;
  bool _showTips = false;
  double _split = 50;
  int? _editor;
  int _gimoFlexSignal = 0;

  String get _poseLabel => _poses
      .firstWhere((item) => item.key == _pose, orElse: () => _poses.first)
      .label;

  List<TransformationPhoto> get _pair => [
    for (var index = 0; index < 2; index++)
      _photoAt((pose: _pose, index: index)),
  ];

  TransformationPhoto _photoAt(TransformationPhotoSlot slot) =>
      _photos[slot] ?? TransformationPhoto.empty();

  bool _poseHasSavedData(String poseKey) =>
      _photoAt((pose: poseKey, index: 0)).isSaved ||
      _photoAt((pose: poseKey, index: 1)).isSaved;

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
        _photos = {
          ...photos,
          for (final slot in _editedSlots) slot: _photos[slot]!,
        };
        if (_notice == 'Could not load photos. Tap to retry.') _notice = '';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _notice = 'Could not load photos. Tap to retry.');
      }
    }
  }

  Future<void> _update(
    TransformationPhotoSlot slot,
    TransformationPhoto photo,
  ) async {
    final before = _photoAt((pose: slot.pose, index: 0));
    final after = slot.index == 1 ? photo : _photoAt((pose: slot.pose, index: 1));
    final shouldCelebrate =
        photo.imageBytes != _photoAt(slot).imageBytes ||
        (before.fat > 0 && after.fat > 0 && after.fat < before.fat) ||
        (before.score > 0 && after.score > 0 && after.score > before.score);

    setState(() {
      _photos[slot] = photo;
      _editedSlots.add(slot);
      _failedSlots.remove(slot);
      _notice = 'Syncing changes...';
      if (shouldCelebrate) _gimoFlexSignal++;
    });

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
      if (mounted) setState(() => _notice = 'This image could not be added.');
    }
  }

  Future<void> _openSharePoster() async {
    HapticFeedback.lightImpact();
    final notice = await showTransformationSharePosterSheet(
      context,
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

  @override
  Widget build(BuildContext context) {
    final imperial = ref.watch(useImperialUnitsProvider);
    final c = context.gym;
    final pair = _pair;
    final editor = _editor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Compact Header + Side | Reveal Segmented Pill
        Row(
          children: [
            Expanded(
              child: Text(
                'TRANSFORMATION',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                  color: c.text,
                ),
              ),
            ),
            const SizedBox(width: 8),
            GymViaSegmentedPill<bool>(
              height: 36,
              fontSize: 11.5,
              horizontalPadding: 11,
              style: GymViaPillStyle.softTinted,
              selected: _sliderView,
              onSelected: (reveal) => setState(() => _sliderView = reveal),
              options: const [
                GymViaPillOption(
                  value: false,
                  label: 'Side',
                  key: Key('transformation-mode-side'),
                ),
                GymViaPillOption(
                  value: true,
                  label: 'Reveal',
                  key: Key('transformation-mode-reveal'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        // 2. 4-Pose Pill Bar (Front · Back · Side · Flexed)
        Row(
          children: [
            for (var i = 0; i < _poses.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: _PosePill(
                  key: ValueKey('transformation-pose-${_poses[i].key}'),
                  label: _poses[i].label,
                  active: _pose == _poses[i].key,
                  hasSavedData: _poseHasSavedData(_poses[i].key),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _pose = _poses[i].key;
                      _editor = null;
                    });
                  },
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        // 3. Interactive Side-by-Side / Curtain Reveal Photo Stage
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
          onEdit: (index) => setState(() => _editor = index),
        ),
        const SizedBox(height: 12),
        // 4. 4-Action Studio Toolbar (Reveal · Align · Natural/Bright/Studio+ · Share)
        Row(
          children: [
            _StudioToolButton(
              key: const Key('transformation-tool-reveal'),
              label: 'Reveal',
              icon: Icons.compare_rounded,
              active: _sliderView,
              onTap: () => setState(() => _sliderView = !_sliderView),
            ),
            const SizedBox(width: 7),
            _StudioToolButton(
              key: const Key('transformation-tool-align'),
              label: 'Align',
              icon: Icons.grid_on_rounded,
              active: _aligned,
              onTap: () => setState(() => _aligned = !_aligned),
            ),
            const SizedBox(width: 7),
            _StudioToolButton(
              key: const Key('transformation-tool-lighting'),
              label: _lighting.label,
              icon: Icons.wb_sunny_outlined,
              active: _lighting.isEnhanced,
              onTap: () => setState(() => _lighting = _lighting.next),
            ),
            const SizedBox(width: 7),
            _StudioToolButton(
              key: const Key('transformation-tool-share'),
              label: 'Share',
              icon: Icons.ios_share_rounded,
              active: false,
              onTap: _openSharePoster,
            ),
          ],
        ),
        const SizedBox(height: 12),
        // 5. Reactive Mini Gimo + Live Delta Scorecard
        TransformationDeltaScorecard(
          pair: pair,
          imperial: imperial,
          gimoFlexSignal: _gimoFlexSignal,
          showTips: _showTips,
          onTapGimo: () => setState(() => _gimoFlexSignal++),
          onToggleTips: () => setState(() => _showTips = !_showTips),
        ),
        // 6. Animated Inline Quick Check-In Panel
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: kGymViaEaseOut,
          alignment: Alignment.topCenter,
          child: editor == null
              ? const SizedBox.shrink()
              : TransformationPhotoEditor(
                  imperial: imperial,
                  slot: (pose: _pose, index: editor),
                  photo: _photoAt((pose: _pose, index: editor)),
                  onClose: () => setState(() => _editor = null),
                  onSwitchSlot: (nextIndex) =>
                      setState(() => _editor = nextIndex),
                  onPickImage: (source) =>
                      unawaited(_pickImage((pose: _pose, index: editor), source)),
                  onEdit: (edit) {
                    final slot = (pose: _pose, index: editor);
                    if (mounted) unawaited(_update(slot, edit(_photoAt(slot))));
                  },
                  onError: (notice) => setState(() => _notice = notice),
                ),
        ),
        // 7. Offline Retry & Sync Status Footer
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
        if (_notice == 'Could not load photos. Tap to retry.')
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Retry loading photos'),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
          child: Text(
            _notice.isEmpty
                ? 'Tap either photo card to upload photos, pick dates, or log weight & body fat. Synced to your account.'
                : _notice,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11.5,
              height: 1.4,
              color: c.muted,
            ),
          ),
        ),
      ],
    );
  }
}

class _PosePill extends StatelessWidget {
  const _PosePill({
    required this.label,
    required this.active,
    required this.hasSavedData,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool active;
  final bool hasSavedData;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gym;
    return TactilePressable(
      onTap: onTap,
      haptic: TactileHaptic.selection,
      semanticLabel: '$label pose',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: kGymViaEaseOut,
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? c.accent : c.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active ? c.accent : c.hairline,
            width: 1.2,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: active ? Colors.white : c.text,
                ),
              ),
            ),
            if (hasSavedData) ...[
              const SizedBox(width: 4),
              Container(
                width: 5.5,
                height: 5.5,
                decoration: BoxDecoration(
                  color: active ? Colors.white : c.accent,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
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
    super.key,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gym;
    return Expanded(
      child: TactilePressable(
        onTap: onTap,
        haptic: TactileHaptic.selection,
        semanticLabel: label,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: kGymViaEaseOut,
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
          decoration: BoxDecoration(
            color: active ? c.accentSoft : c.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: active ? c.accent : c.hairline,
              width: active ? 1.4 : 1.2,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 19,
                color: active ? c.accent : c.text,
              ),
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
                    color: c.text,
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
