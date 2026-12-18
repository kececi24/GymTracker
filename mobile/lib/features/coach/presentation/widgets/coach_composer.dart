import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';

class CoachComposer extends StatelessWidget {
  const CoachComposer({
    required this.controller,
    required this.accent,
    required this.onAccent,
    required this.hintText,
    required this.enabled,
    required this.sending,
    required this.onChanged,
    required this.onSend,
    this.imageBytes,
    this.onPickImage,
    this.onRemoveImage,
    this.maxLength = 1000,
    this.topBar,
    super.key,
  });

  final TextEditingController controller;
  final Color accent;
  final Color onAccent;
  final String hintText;
  final bool enabled;
  final bool sending;
  final VoidCallback onChanged;
  final VoidCallback onSend;
  final Uint8List? imageBytes;
  final VoidCallback? onPickImage;
  final VoidCallback? onRemoveImage;
  final int maxLength;
  final Widget? topBar;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final canSend =
        enabled &&
        !sending &&
        (controller.text.trim().isNotEmpty || imageBytes != null);

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (topBar != null) ...[topBar!, const SizedBox(height: 6)],
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: colors.surface.withValues(alpha: .94),
              border: Border.all(color: colors.text.withValues(alpha: .12)),
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .22),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (imageBytes != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            imageBytes!,
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Photo attached',
                            style: GymTypography.body(
                              fontSize: 12,
                              color: colors.text,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove photo',
                          onPressed: onRemoveImage,
                          icon: const Icon(Icons.close, size: 18),
                        ),
                      ],
                    ),
                  ),
                Row(
                  children: [
                    if (onPickImage != null) ...[
                      IconButton(
                        key: const Key('chat-add-attachment'),
                        tooltip: 'Add photo',
                        onPressed: enabled && !sending ? onPickImage : null,
                        icon: const Icon(Icons.add, size: 19),
                        style: IconButton.styleFrom(
                          backgroundColor: colors.fill,
                          foregroundColor: colors.text,
                          side: BorderSide(
                            color: colors.text.withValues(alpha: .12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: TextField(
                        key: const Key('chat-input'),
                        controller: controller,
                        enabled: enabled && !sending,
                        maxLength: maxLength,
                        maxLines: 4,
                        minLines: 1,
                        textInputAction: TextInputAction.send,
                        onChanged: (_) => onChanged(),
                        onSubmitted: (_) {
                          if (canSend) onSend();
                        },
                        style: GymTypography.body(
                          fontSize: 13,
                          color: colors.text,
                        ),
                        decoration: InputDecoration(
                          hintText: enabled ? hintText : 'Coach unavailable',
                          hintStyle: GymTypography.body(
                            fontSize: 12,
                            color: colors.muted,
                          ),
                          counterText: '',
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      key: const Key('chat-send'),
                      tooltip: 'Send message',
                      onPressed: canSend ? onSend : null,
                      icon: const Icon(Icons.send_outlined, size: 18),
                      style: IconButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: onAccent,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
