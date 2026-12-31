import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../application/coach_models.dart';
import 'coach_avatar.dart';

class CoachDateDivider extends StatelessWidget {
  const CoachDateDivider({required this.date, super.key});

  final DateTime date;

  static bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final today = DateTime.now();
    final yesterday = today.subtract(const Duration(days: 1));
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
    final label = sameDay(date, today)
        ? 'TODAY'
        : sameDay(date, yesterday)
        ? 'YESTERDAY'
        : '${date.day} ${months[date.month - 1]} ${date.year}'.toUpperCase();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Expanded(child: Divider(color: colors.hairline, height: 1)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9),
            child: Text(
              label,
              style: GymTypography.display(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: colors.muted,
                letterSpacing: .96,
              ),
            ),
          ),
          Expanded(child: Divider(color: colors.hairline, height: 1)),
        ],
      ),
    );
  }
}

class CoachMessageBubble extends StatelessWidget {
  const CoachMessageBubble({
    required this.message,
    required this.accent,
    required this.onAccent,
    this.avatarAsset,
    this.onReport,
    super.key,
  });

  final CoachMessageItem message;
  final Color accent;
  final Color onAccent;
  final String? avatarAsset;
  final VoidCallback? onReport;

  static final _bold = RegExp(r'(?<![\\*])\*\*([^*\r\n]+)\*\*(?!\*)');

  Widget _messageText(TextStyle style) {
    final text = message.text;
    if (message.isUser) return Text(text, style: style);

    final spans = <TextSpan>[];
    var offset = 0;
    for (final match in _bold.allMatches(text)) {
      if (offset < match.start) {
        spans.add(TextSpan(text: text.substring(offset, match.start)));
      }
      spans.add(
        TextSpan(
          text: match.group(1),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      );
      offset = match.end;
    }
    if (spans.isEmpty) return Text(text, style: style);
    if (offset < text.length) spans.add(TextSpan(text: text.substring(offset)));
    return Text.rich(TextSpan(children: spans), style: style);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final isUser = message.isUser;
    final width = MediaQuery.sizeOf(context).width;

    final bubble = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width * .74),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isUser ? accent : colors.card,
          border: Border.all(color: isUser ? accent : colors.accentHairline),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(21),
            topRight: const Radius.circular(21),
            bottomLeft: Radius.circular(isUser ? 15 : 5),
            bottomRight: Radius.circular(isUser ? 5 : 15),
          ),
          boxShadow: [
            BoxShadow(
              color: isUser
                  ? accent.withValues(alpha: .2)
                  : Colors.black.withValues(alpha: .12),
              blurRadius: isUser ? 18 : 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.imageData != null && message.imageData!.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: Image.memory(
                  base64Decode(message.imageData!),
                  width: 200,
                  fit: BoxFit.cover,
                ),
              ),
            if (message.text.isNotEmpty) ...[
              if (message.imageData != null && message.imageData!.isNotEmpty)
                const SizedBox(height: 8),
              _messageText(
                GymTypography.body(
                  fontSize: 13,
                  height: 1.5,
                  color: isUser ? onAccent : colors.text,
                ),
              ),
            ],
          ],
        ),
      ),
    );

    if (isUser) {
      return Row(mainAxisAlignment: MainAxisAlignment.end, children: [bubble]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        CoachAvatar(accent: accent, size: 30, avatarAsset: avatarAsset),
        const SizedBox(width: 8),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              bubble,
              if (onReport != null)
                IconButton(
                  tooltip: 'Report Coach response',
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  onPressed: onReport,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
