import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';
import 'transformation_store.dart';
import 'collage_export_io.dart'
    if (dart.library.html) 'collage_export_web.dart'
    as collage_export;

class TransformationView extends StatefulWidget {
  const TransformationView({super.key});

  @override
  State<TransformationView> createState() => _TransformationViewState();
}

class _TransformationViewState extends State<TransformationView> {
  static const poses = [
    'All Poses',
    'Front',
    'Back',
    'Left Side',
    'Front Flexed',
  ];
  final _store = TransformationStore();
  final _collageKey = GlobalKey();
  Map<String, List<TransformationPhoto>> _photos = {};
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
  int? _pendingSlot;

  String get _activePose => _pose == 'All Poses' ? 'Front' : _pose;
  List<TransformationPhoto> get _pair =>
      _photos[_activePose] ??
      [TransformationPhoto.empty(), TransformationPhoto.empty()];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final photos = await _store.load();
      if (mounted) setState(() => _photos = photos);
    } catch (_) {
      if (mounted) {
        setState(() => _notice = 'Could not load photos. Tap to retry.');
      }
    }
  }

  Future<void> _update(int index, TransformationPhoto photo) async {
    final next = Map<String, List<TransformationPhoto>>.from(_photos);
    final pair = List<TransformationPhoto>.from(_pair);
    pair[index] = photo;
    next[_activePose] = pair;
    setState(() {
      _photos = next;
      _notice = 'Syncing changes...';
    });
    try {
      await _store.savePhoto(_activePose, index, photo);
      if (mounted) {
        setState(() {
          _pendingSlot = null;
          _notice = 'Changes synced to your account.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _pendingSlot = index;
          _notice = 'Could not sync changes.';
        });
      }
    }
  }

  Future<void> _retry() async {
    final slot = _pendingSlot;
    if (slot != null) await _update(slot, _pair[slot]);
  }

  Future<void> _pickImage(int index) async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1000,
        maxHeight: 1000,
      );
      if (image == null) return;
      final imageData = await _store.keepImage(image);
      await _update(index, _pair[index].copyWith(imageData: imageData));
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
      details.add('${_signed(pair[1].weight - pair[0].weight)} kg');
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
    if (_pair.any((photo) => photo.imageData == null)) {
      setState(() => _notice = 'Add both photos before exporting a collage.');
      return;
    }
    try {
      final boundary =
          _collageKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('Collage is not visible');
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Could not encode image');
      final notice = await collage_export.saveCollage(
        data.buffer.asUint8List(),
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

  String _signed(num value) => '${value > 0 ? '+' : ''}${_number(value)}';
  String _number(num value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(1);
  String _date(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year.toString().substring(2)}';
  }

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
    final c = context.gym;
    final pair = _pair;
    final hasPair = pair.every((photo) => photo.isSaved);
    final ordered = _pairing == 'Latest first' ? pair.reversed.toList() : pair;
    final days = pair[1].date.difference(pair[0].date).inDays.abs();
    final scoreDelta = pair[1].score - pair[0].score;
    final fatDelta = pair[1].fat - pair[0].fat;
    final weightDelta = pair[1].weight - pair[0].weight;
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
          child: _sliderView
              ? _sliderPair(ordered)
              : _collage
              ? Column(
                  children: [
                    _photoCard(
                      ordered[0],
                      pair.indexOf(ordered[0]),
                      height: 270,
                    ),
                    const SizedBox(height: 7),
                    _photoCard(
                      ordered[1],
                      pair.indexOf(ordered[1]),
                      height: 270,
                    ),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _photoCard(
                        ordered[0],
                        pair.indexOf(ordered[0]),
                        height: 270,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: _photoCard(
                        ordered[1],
                        pair.indexOf(ordered[1]),
                        height: 270,
                      ),
                    ),
                  ],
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
                  'Weight change: ${pair.every((photo) => photo.weight > 0) ? '${_signed(weightDelta)} kg' : 'not recorded'}. Body-fat change: ${pair.every((photo) => photo.fat > 0) ? '${_signed(fatDelta)} percentage points' : 'not recorded'}.',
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
        if (_editor != null) _editorForm(_editor!),
        if (_pendingSlot != null)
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

  Widget _photoCard(
    TransformationPhoto photo,
    int index, {
    required double height,
  }) {
    final c = context.gym;
    final imageData = photo.imageData;
    final hasImage = imageData != null;
    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.hairline),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasImage)
            ColorFiltered(
              colorFilter: ColorFilter.matrix(<double>[
                _brightness / 100,
                0,
                0,
                0,
                0,
                0,
                _brightness / 100,
                0,
                0,
                0,
                0,
                0,
                _brightness / 100,
                0,
                0,
                0,
                0,
                0,
                1,
                0,
              ]),
              child: Transform.scale(
                scale: _aligned ? 1.08 : 1,
                child: Image.memory(
                  base64Decode(imageData),
                  fit: BoxFit.cover,
                  alignment: _aligned
                      ? const Alignment(0, -.2)
                      : Alignment.center,
                ),
              ),
            )
          else
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.image_outlined,
                    size: 45,
                    color: c.muted.withValues(alpha: .65),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Add ${_activePose.toLowerCase()} photo',
                    textAlign: TextAlign.center,
                    style: GymTypography.body(fontSize: 10, color: c.muted),
                  ),
                ],
              ),
            ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x47000000),
                  Colors.transparent,
                  Color(0xE0000000),
                ],
                stops: [0, .4, 1],
              ),
            ),
          ),
          if (_aligned)
            IgnorePointer(
              child: Column(
                children: List.generate(
                  3,
                  (_) => Expanded(
                    child: Row(
                      children: List.generate(
                        2,
                        (_) => Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: c.accent.withValues(alpha: .28),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            top: 10,
            left: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xDB080810),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                index == 0 ? 'EARLIER' : 'LATER',
                style: GymTypography.display(
                  fontSize: 8,
                  fontWeight: FontWeight.w600,
                  letterSpacing: .64,
                  color: const Color(0xFFF0F0F8),
                ),
              ),
            ),
          ),
          Positioned(
            top: 9,
            right: 7,
            child: Semantics(
              button: true,
              container: true,
              excludeSemantics: true,
              label: 'Edit photo',
              child: InkWell(
                onTap: () => setState(() => _editor = index),
                borderRadius: BorderRadius.circular(30),
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xDB080810),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: .09),
                    ),
                  ),
                  child: Icon(Icons.edit_outlined, size: 16, color: c.accent),
                ),
              ),
            ),
          ),
          Positioned(
            left: 11,
            right: 8,
            bottom: 11,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (photo.isSaved)
                  Text(
                    _date(photo.date),
                    style: GymTypography.body(
                      fontSize: 8,
                      color: const Color(0xFFD4D4DF),
                    ),
                  ),
                const SizedBox(height: 2),
                if (photo.isSaved && photo.weight > 0)
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: _number(photo.weight),
                          style: GymTypography.display(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFFF0F0F8),
                          ),
                        ),
                        TextSpan(
                          text: ' kg',
                          style: GymTypography.display(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFFF0F0F8),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 2),
                if (photo.isSaved && (photo.fat > 0 || photo.score > 0))
                  Text(
                    [
                      if (photo.fat > 0) 'BF ${_number(photo.fat)}%',
                      if (photo.score > 0) 'Score ${photo.score}',
                    ].join(' · '),
                    style: GymTypography.body(
                      fontSize: 8,
                      color: const Color(0xFFD4D4DF),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sliderPair(List<TransformationPhoto> ordered) {
    final firstIndex = _pairing == 'Latest first' ? 1 : 0;
    final secondIndex = 1 - firstIndex;
    final c = context.gym;
    return Column(
      children: [
        SizedBox(
          height: 320,
          child: LayoutBuilder(
            builder: (context, constraints) => ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _photoCard(ordered[1], secondIndex, height: 320),
                  ),
                  Positioned.fill(
                    child: ClipRect(
                      clipper: _SplitClipper(_split / 100),
                      child: _photoCard(ordered[0], firstIndex, height: 320),
                    ),
                  ),
                  Positioned(
                    left: constraints.maxWidth * _split / 100 - 1,
                    top: 0,
                    bottom: 0,
                    child: Container(width: 2, color: c.accent),
                  ),
                  Positioned(
                    left: constraints.maxWidth * _split / 100 - 16,
                    top: 144,
                    child: Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.accent,
                        shape: BoxShape.circle,
                      ),
                      child: const Text(
                        '↔',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              'Reveal',
              style: GymTypography.body(fontSize: 10, color: c.muted),
            ),
            Expanded(
              child: Slider(
                value: _split,
                min: 0,
                max: 100,
                activeColor: c.accent,
                onChanged: (value) => setState(() => _split = value),
              ),
            ),
          ],
        ),
      ],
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

  Widget _editorForm(int index) {
    final c = context.gym;
    final photo = _pair[index];
    return Container(
      margin: const EdgeInsets.only(top: 13),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: c.card,
        border: Border.all(color: c.accent.withValues(alpha: .28)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'EDIT ${index == 0 ? 'EARLIER' : 'LATER'} PHOTO',
                  style: GymTypography.display(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: c.text,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close editor',
                onPressed: () => setState(() => _editor = null),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          Text(
            'Choose ${_activePose.toLowerCase()} photo',
            style: GymTypography.body(fontSize: 9, color: c.muted),
          ),
          const SizedBox(height: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: double.infinity,
              minHeight: 48,
            ),
            child: OutlinedButton.icon(
              onPressed: () => _pickImage(index),
              icon: Icon(
                Icons.add_photo_alternate_outlined,
                size: 17,
                color: c.accent,
              ),
              label: Text(
                'Choose image',
                style: GymTypography.body(fontSize: 10, color: c.text),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _field(
                  'Date',
                  InkWell(
                    onTap: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: photo.date,
                        firstDate: DateTime(1900),
                        lastDate: DateTime(2100),
                      );
                      if (date != null) {
                        await _update(index, photo.copyWith(date: date));
                      }
                    },
                    child: _fieldBox(
                      '${photo.date.year}-${photo.date.month.toString().padLeft(2, '0')}-${photo.date.day.toString().padLeft(2, '0')}',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _field(
                  'Weight (kg)',
                  _numberInput(index, 'weight', photo.weight, 500),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: _field(
                  'Body fat (%)',
                  _numberInput(index, 'fat', photo.fat, 100),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _field(
                  'Personal score',
                  _numberInput(index, 'score', photo.score.toDouble(), 100),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _field(String label, Widget child) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: GymTypography.body(fontSize: 9, color: context.gym.muted),
      ),
      const SizedBox(height: 5),
      child,
    ],
  );

  Widget _fieldBox(String text) {
    final c = context.gym;
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      width: double.infinity,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: c.background,
        border: Border.all(color: c.hairline),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(text, style: GymTypography.body(fontSize: 10, color: c.text)),
    );
  }

  Widget _numberInput(int index, String field, double value, double max) {
    final c = context.gym;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: TextFormField(
        key: ValueKey('$_activePose-$index-$field'),
        initialValue: value == 0 ? '' : _number(value),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: GymTypography.body(fontSize: 10, color: c.text),
        decoration: InputDecoration(
          filled: true,
          fillColor: c.background,
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: c.hairline),
            borderRadius: BorderRadius.circular(9),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(color: c.accent),
            borderRadius: BorderRadius.circular(9),
          ),
        ),
        onFieldSubmitted: (input) {
          final parsed = double.tryParse(input);
          if (parsed == null || parsed < 0 || parsed > max) {
            setState(
              () => _notice = 'Enter a value between 0 and ${max.toInt()}.',
            );
            return;
          }
          final photo = _pair[index];
          if (field == 'weight') _update(index, photo.copyWith(weight: parsed));
          if (field == 'fat') _update(index, photo.copyWith(fat: parsed));
          if (field == 'score') {
            _update(index, photo.copyWith(score: parsed.round()));
          }
        },
      ),
    );
  }
}

class _SplitClipper extends CustomClipper<Rect> {
  const _SplitClipper(this.fraction);
  final double fraction;
  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * fraction, size.height);
  @override
  bool shouldReclip(covariant _SplitClipper oldClipper) =>
      oldClipper.fraction != fraction;
}
