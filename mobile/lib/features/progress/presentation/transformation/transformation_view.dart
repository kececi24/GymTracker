import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/storage/collage_export.dart';
import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../../profile/presentation/unit_preference.dart';
import '../../data/transformation_photo_repository.dart';
import '../../domain/transformation_photo.dart';
import 'transformation_photo_comparison.dart';
import 'transformation_photo_editor.dart';
import 'transformation_photo_formatter.dart';

class TransformationView extends ConsumerStatefulWidget {
  const TransformationView({super.key});

  @override
  ConsumerState<TransformationView> createState() => _TransformationViewState();
}

class _TransformationViewState extends ConsumerState<TransformationView> {
  static const poses = [
    'All Poses',
    'Front',
    'Back',
    'Left Side',
    'Front Flexed',
  ];
  final _collageKey = GlobalKey();
  Map<TransformationPhotoSlot, TransformationPhoto> _photos = {};
  final _editedSlots = <TransformationPhotoSlot>{};
  final _failedSlots = <TransformationPhotoSlot>{};
  final _saves = <TransformationPhotoSlot, Future<bool>>{};
  String _pose = 'Front';
  String _pairing = 'Largest BF difference';
  String _notice = '';
  bool _sliderView = false;
  bool _aligned = false;
  bool _lighting = false;
  bool _collage = false;
  bool _compare = false;
  double _split = 50;
  double _brightness = 100;
  int? _editor;

  String get _activePose => _pose == 'All Poses' ? 'Front' : _pose;
  List<TransformationPhoto> get _pair => [
    for (var index = 0; index < 2; index++)
      _photoAt((pose: _activePose, index: index)),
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
    setState(() {
      _photos[slot] = photo;
      _editedSlots.add(slot);
      _failedSlots.remove(slot);
      _notice = 'Syncing changes...';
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

  Future<void> _pickImage(TransformationPhotoSlot slot) async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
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

  Future<void> _share() async {
    if (!_pair.every((photo) => photo.isSaved)) {
      setState(() => _notice = 'Add both photos before sharing a summary.');
      return;
    }
    final pair = _pair;
    final days = pair[1].date.difference(pair[0].date).inDays.abs();
    final details = <String>[];
    if (pair.every((photo) => photo.weight > 0)) {
      final imperial = ref.read(useImperialUnitsProvider);
      final delta = weightForDisplay(
        pair[1].weight - pair[0].weight,
        imperial: imperial,
      );
      details.add('${_signed(delta)} ${weightUnit(imperial: imperial)}');
    }
    if (pair.every((photo) => photo.fat > 0)) {
      details.add('${_signed(pair[1].fat - pair[0].fat)} body-fat points');
    }
    await Clipboard.setData(
      ClipboardData(
        text:
            'My GymVia progress over $days days${details.isEmpty ? '.' : ': ${details.join(', ')}.'}',
      ),
    );
    if (mounted) setState(() => _notice = 'Progress summary copied.');
  }

  Future<void> _exportCollage() async {
    if (_pair.any((photo) => photo.imageBytes == null)) {
      setState(() => _notice = 'Add both photos before exporting a collage.');
      return;
    }
    try {
      final boundary =
          _collageKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('Collage is not visible');
      final image = await boundary.toImage(pixelRatio: 3);
      final ByteData? data;
      try {
        data = await image.toByteData(format: ui.ImageByteFormat.png);
      } finally {
        image.dispose();
      }
      if (data == null) throw StateError('Could not encode image');
      final notice = await saveCollage(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      if (mounted) {
        setState(() => _notice = notice);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _notice =
              'Could not export these photos. Try uploading them again.',
        );
      }
    }
  }

  String _signed(num value) =>
      '${value > 0 ? '+' : ''}${formatPhotoNumber(value)}';
  Future<void> _showScanAlert() => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Scan'),
      content: const Text('We are developing this feature.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('OK'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final imperial = ref.watch(useImperialUnitsProvider);
    final c = context.gym;
    final pair = _pair;
    final hasPair = pair.every((photo) => photo.isSaved);
    final editor = _editor;
    final days = pair[1].date.difference(pair[0].date).inDays.abs();
    final scoreDelta = pair[1].score - pair[0].score;
    final fatDelta = pair[1].fat - pair[0].fat;
    final weightDelta = weightForDisplay(
      pair[1].weight - pair[0].weight,
      imperial: imperial,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'TRANSFORMATION',
                style: GymTypography.display(
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  height: 1,
                  color: c.text,
                ),
              ),
            ),
            Semantics(
              button: true,
              label: 'Scan',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _showScanAlert,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: c.accent.withValues(alpha: .1),
                      border: Border.all(color: c.accent.withValues(alpha: .3)),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.crop_free, size: 20, color: c.accent),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 17),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final pose in poses)
                Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: _tab(
                    pose,
                    pose == _pose,
                    () => setState(() {
                      _pose = pose;
                      _editor = null;
                    }),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: c.card,
                  border: Border.all(color: c.hairline),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: _pairing,
                    dropdownColor: c.card,
                    style: GymTypography.display(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: c.text,
                    ),
                    items:
                        const [
                              'Largest BF difference',
                              'Oldest first',
                              'Latest first',
                            ]
                            .map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: Text(
                                  value,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                    onChanged: (value) =>
                        setState(() => _pairing = value ?? _pairing),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                children: [
                  _viewButton(
                    'Side by Side',
                    !_sliderView,
                    () => setState(() => _sliderView = false),
                  ),
                  _viewButton(
                    'Slider',
                    _sliderView,
                    () => setState(() => _sliderView = true),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 11),
        if (_pose == 'All Poses')
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'Showing Front. Choose another pose to add its comparison pair.',
              style: GymTypography.body(fontSize: 10, color: c.muted),
            ),
          ),
        RepaintBoundary(
          key: _collageKey,
          child: TransformationPhotoComparison(
            imperial: imperial,
            photos: pair,
            pose: _activePose,
            latestFirst: _pairing == 'Latest first',
            showSlider: _sliderView,
            showCollage: _collage,
            aligned: _aligned,
            split: _split,
            brightness: _brightness,
            onSplitChanged: (value) => setState(() => _split = value),
            onEdit: (index) => setState(() => _editor = index),
          ),
        ),
        if (hasPair)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 15),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 14,
              runSpacing: 5,
              children: [
                Text('$days days', style: _deltaStyle(c)),
                if (pair.every((photo) => photo.score > 0))
                  Text('Score ${_signed(scoreDelta)}', style: _deltaStyle(c)),
                if (pair.every((photo) => photo.fat > 0))
                  Text('BF ${_signed(fatDelta)} pp', style: _deltaStyle(c)),
              ],
            ),
          ),
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => setState(() => _compare = !_compare),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [c.accent.withValues(alpha: .14), c.card],
                ),
                border: Border.all(color: c.accent.withValues(alpha: .25)),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(Icons.crop_free, size: 20, color: c.accent),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Compare my progress',
                          style: GymTypography.display(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: c.text,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Measurements, photo consistency,\nand your next focus',
                          style: GymTypography.body(
                            fontSize: 9,
                            height: 1.4,
                            color: c.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.accent,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      _compare ? '−' : '→',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_compare && hasPair)
          Container(
            margin: const EdgeInsets.only(top: 9),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: c.surface,
              border: Border.all(color: c.hairline),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'YOUR COMPARISON NOTES',
                  style: GymTypography.display(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Weight change: ${pair.every((photo) => photo.weight > 0) ? '${_signed(weightDelta)} ${weightUnit(imperial: imperial)}' : 'not recorded'}. Body-fat change: ${pair.every((photo) => photo.fat > 0) ? '${_signed(fatDelta)} percentage points' : 'not recorded'}.',
                  style: GymTypography.body(
                    fontSize: 10,
                    height: 1.45,
                    color: c.muted,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'For a fair comparison, use the same pose, distance, camera height, and lighting.',
                  style: GymTypography.body(
                    fontSize: 10,
                    height: 1.45,
                    color: c.muted,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Measurements and scores are manually entered, not image analysis.',
                  style: GymTypography.body(fontSize: 9, color: c.accent),
                ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            _tool('Share', Icons.ios_share_outlined, false, _share),
            const SizedBox(width: 5),
            _tool(
              'Collage',
              Icons.grid_view_rounded,
              _collage,
              () => setState(() {
                _collage = !_collage;
                if (_collage) _sliderView = false;
              }),
            ),
            const SizedBox(width: 5),
            _tool(
              'Align',
              Icons.align_vertical_center,
              _aligned,
              () => setState(() => _aligned = !_aligned),
            ),
            const SizedBox(width: 5),
            _tool(
              'Lighting',
              Icons.wb_sunny_outlined,
              _lighting,
              () => setState(() => _lighting = !_lighting),
            ),
          ],
        ),
        if (_lighting)
          Container(
            margin: const EdgeInsets.only(top: 9),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              children: [
                Text(
                  'Lighting',
                  style: GymTypography.body(fontSize: 10, color: c.muted),
                ),
                Expanded(
                  child: Slider(
                    value: _brightness,
                    min: 60,
                    max: 150,
                    activeColor: c.accent,
                    onChanged: (value) => setState(() => _brightness = value),
                  ),
                ),
                Text(
                  '${_brightness.round()}%',
                  style: GymTypography.body(fontSize: 10, color: c.muted),
                ),
              ],
            ),
          ),
        if (_collage)
          Padding(
            padding: const EdgeInsets.only(top: 9),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: FilledButton(
                onPressed: _exportCollage,
                style: FilledButton.styleFrom(
                  backgroundColor: c.accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
                child: Text(
                  'Download comparison collage',
                  style: GymTypography.display(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        if (editor != null) _buildEditor((pose: _activePose, index: editor)),
        if (_failedSlots.isNotEmpty)
          TextButton(onPressed: _retry, child: const Text('Retry sync')),
        if (_notice == 'Could not load photos. Tap to retry.')
          TextButton(
            onPressed: _load,
            child: const Text('Retry loading photos'),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
          child: Text(
            _notice.isEmpty
                ? 'Tap a pencil to add photos and measurements. Synced to your account.'
                : _notice,
            style: GymTypography.body(
              fontSize: 10,
              height: 1.45,
              color: c.muted,
            ),
          ),
        ),
      ],
    );
  }

  TextStyle _deltaStyle(GymColors c) => GymTypography.display(
    fontSize: 10,
    fontWeight: FontWeight.w600,
    letterSpacing: .4,
    color: c.accent,
  );

  Widget _tab(String label, bool active, VoidCallback onTap) {
    final c = context.gym;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: active ? c.accent : c.surface,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          label,
          style: GymTypography.display(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: .4,
            color: active ? Colors.white : c.muted,
          ),
        ),
      ),
    );
  }

  Widget _viewButton(String label, bool active, VoidCallback onTap) {
    final c = context.gym;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: active ? c.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: GymTypography.display(
            fontSize: 9,
            fontWeight: FontWeight.w600,
            color: active ? Colors.white : c.muted,
          ),
        ),
      ),
    );
  }

  Widget _tool(String label, IconData icon, bool active, VoidCallback onTap) {
    final c = context.gym;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          constraints: const BoxConstraints(minHeight: 62),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          decoration: BoxDecoration(
            color: active ? c.accent.withValues(alpha: .14) : c.card,
            border: Border.all(
              color: active ? c.accent.withValues(alpha: .55) : c.hairline,
            ),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: active ? c.accent : c.text),
              const SizedBox(height: 5),
              Text(
                label,
                style: GymTypography.display(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: active ? c.accent : c.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditor(TransformationPhotoSlot slot) =>
      TransformationPhotoEditor(
        imperial: ref.watch(useImperialUnitsProvider),
        slot: slot,
        photo: _photoAt(slot),
        onClose: () => setState(() => _editor = null),
        onPickImage: () => unawaited(_pickImage(slot)),
        onEdit: (edit) {
          if (mounted) unawaited(_update(slot, edit(_photoAt(slot))));
        },
        onError: (notice) => setState(() => _notice = notice),
      );
}
