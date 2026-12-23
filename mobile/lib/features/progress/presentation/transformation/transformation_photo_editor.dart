import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../domain/transformation_photo.dart';
import 'transformation_photo_formatter.dart';

typedef TransformationPhotoEdit = TransformationPhoto Function(
  TransformationPhoto current,
);

class TransformationPhotoEditor extends StatelessWidget {
  const TransformationPhotoEditor({
    required this.slot,
    required this.photo,
    required this.onClose,
    required this.onPickImage,
    required this.onEdit,
    required this.onError,
    this.imperial = false,
    super.key,
  });

  final TransformationPhotoSlot slot;
  final TransformationPhoto photo;
  final VoidCallback onClose;
  final VoidCallback onPickImage;
  final ValueChanged<TransformationPhotoEdit> onEdit;
  final ValueChanged<String> onError;
  final bool imperial;

  @override
  Widget build(BuildContext context) {
    final c = context.gym;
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
                  'EDIT ${slot.index == 0 ? 'EARLIER' : 'LATER'} PHOTO',
                  style: GymTypography.display(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: c.text,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close editor',
                onPressed: onClose,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          Text(
            'Choose ${slot.pose.toLowerCase()} photo',
            style: GymTypography.body(fontSize: 9, color: c.muted),
          ),
          const SizedBox(height: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: double.infinity,
              minHeight: 48,
            ),
            child: OutlinedButton.icon(
              onPressed: onPickImage,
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
                  context,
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
                        onEdit((current) => current.copyWith(date: date));
                      }
                    },
                    child: _fieldBox(
                      context,
                      '${photo.date.year}-${photo.date.month.toString().padLeft(2, '0')}-${photo.date.day.toString().padLeft(2, '0')}',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _field(
                  context,
                  'Weight (${weightUnit(imperial: imperial)})',
                  _numberInput(context, 'weight', photo.weight, 500),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: _field(
                  context,
                  'Body fat (%)',
                  _numberInput(context, 'fat', photo.fat, 100),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _field(
                  context,
                  'Personal score',
                  _numberInput(context, 'score', photo.score.toDouble(), 100),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _field(BuildContext context, String label, Widget child) => Column(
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

  Widget _fieldBox(BuildContext context, String text) {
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

  Widget _numberInput(
    BuildContext context,
    String field,
    double value,
    double max,
  ) {
    final c = context.gym;
    final isWeight = field == 'weight';
    final displayText = value == 0
        ? ''
        : isWeight
        ? formatWeightInput(value, imperial: imperial)
        : formatPhotoNumber(value);
    final displayMaxText = isWeight
        ? formatWeightInput(max, imperial: imperial)
        : '${max.toInt()}';
    final displayMax = double.parse(displayMaxText);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: TextFormField(
        key: isWeight && imperial
            ? ValueKey('${slot.pose}-${slot.index}-$field-lb')
            : ValueKey('${slot.pose}-${slot.index}-$field'),
        initialValue: displayText,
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
          final text = input.trim();
          if (text == displayText) return;
          final parsed = text.isEmpty ? 0.0 : double.tryParse(text);
          if (parsed == null ||
              !parsed.isFinite ||
              parsed < 0 ||
              parsed > displayMax) {
            final unit = isWeight ? ' ${weightUnit(imperial: imperial)}' : '';
            onError('Enter a value between 0 and $displayMaxText$unit.');
            return;
          }
          onEdit(
            (current) => switch (field) {
              'weight' => current.copyWith(
                weight: roundWeightToStoragePrecision(
                  weightFromDisplay(parsed, imperial: imperial),
                ),
              ),
              'fat' => current.copyWith(fat: parsed),
              _ => current.copyWith(score: parsed.round()),
            },
          );
        },
      ),
    );
  }
}
