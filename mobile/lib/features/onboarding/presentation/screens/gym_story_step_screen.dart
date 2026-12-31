import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/gym_typography.dart';
import '../../data/onboarding_options.dart';
import '../theme/onboarding_palette.dart';
import '../widgets/onboarding_widgets.dart';

/// Optional AI Coach setup screen with inline prompt chips that toggle text
/// directly into the on-screen story editor (no jarring modal hijack).
class GymStoryStepScreen extends StatefulWidget {
  const GymStoryStepScreen({
    required this.story,
    required this.scale,
    required this.onPromptSelected,
    required this.onStoryChanged,
    this.enabled = true,
    super.key,
  });

  final String story;
  final double scale;
  final ValueChanged<String> onPromptSelected;
  final ValueChanged<String> onStoryChanged;
  final bool enabled;

  @override
  State<GymStoryStepScreen> createState() => _GymStoryStepScreenState();
}

class _GymStoryStepScreenState extends State<GymStoryStepScreen> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.story,
  );

  @override
  void didUpdateWidget(covariant GymStoryStepScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.story != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.story,
        selection: TextSelection.collapsed(offset: widget.story.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = OnboardingPalette.of(context);
    final s = widget.scale;
    final trimmedStory = widget.story.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OnboardingHeader(
          eyebrow: 'Optional coach setup',
          title: 'What should your coach know?',
          subtitle: 'Share what would make training feel more doable for you.',
          scale: s,
        ),
        SizedBox(height: 20 * s),
        Text(
          'Start with a prompt',
          style: GymTypography.body(
            color: palette.text,
            fontSize: 15 * s,
            fontWeight: FontWeight.w700,
          ),
        ),
        SizedBox(height: 10 * s),
        Wrap(
          spacing: 8 * s,
          runSpacing: 8 * s,
          children: [
            for (var i = 0; i < gymStoryPromptChips.length; i++)
              _PromptChip(
                index: i,
                label: gymStoryPromptChips[i].$1,
                added: trimmedStory.contains(gymStoryPromptChips[i].$2),
                enabled: widget.enabled,
                scale: s,
                onTap: widget.enabled
                    ? () => widget.onPromptSelected(gymStoryPromptChips[i].$2)
                    : null,
              ),
          ],
        ),
        SizedBox(height: 20 * s),
        Row(
          children: [
            Expanded(
              child: Text(
                'In your own words',
                style: GymTypography.body(
                  color: palette.text,
                  fontSize: 15 * s,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (widget.story.isNotEmpty)
              Text(
                '${widget.story.length} / 1500',
                style: GymTypography.body(
                  color: palette.muted,
                  fontSize: 11.5 * s,
                ),
              ),
          ],
        ),
        SizedBox(height: 10 * s),
        TextField(
          key: const ValueKey('onboarding-gym-story'),
          controller: _controller,
          enabled: widget.enabled,
          minLines: 4,
          maxLines: 6,
          maxLength: 1500,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.newline,
          onChanged: widget.onStoryChanged,
          style: GymTypography.body(
            color: palette.text,
            fontSize: 14.5 * s,
            height: 1.45,
          ),
          decoration: InputDecoration(
            hintText: 'I’m getting back into training and want to...',
            hintStyle: GymTypography.body(
              color: palette.muted,
              fontSize: 14.5 * s,
              height: 1.45,
            ),
            filled: true,
            fillColor: palette.card,
            counterText: '',
            contentPadding: EdgeInsets.all(16 * s),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16 * s),
              borderSide: BorderSide(color: palette.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16 * s),
              borderSide: BorderSide(color: palette.accentBorder, width: 1.4),
            ),
          ),
        ),
        SizedBox(height: 12 * s),
        OnboardingInfoBanner(
          icon: Icons.chat_bubble_outline_rounded,
          text: 'Your AI coach can use this to tailor suggestions.',
          scale: s,
        ),
      ],
    );
  }
}

class _PromptChip extends StatelessWidget {
  const _PromptChip({
    required this.index,
    required this.label,
    required this.added,
    required this.enabled,
    required this.scale,
    required this.onTap,
  });

  final int index;
  final String label;
  final bool added;
  final bool enabled;
  final double scale;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OnboardingPalette.of(context);
    final s = scale;
    return Opacity(
      opacity: enabled ? 1.0 : 0.55,
      child: Semantics(
        button: true,
        selected: added,
        enabled: enabled,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: ValueKey('onboarding-story-chip-$index'),
            onTap: onTap == null
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    onTap!();
                  },
            borderRadius: BorderRadius.circular(12 * s),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              constraints: const BoxConstraints(minHeight: 48),
              padding: EdgeInsets.symmetric(
                horizontal: 13 * s,
                vertical: 10 * s,
              ),
              decoration: BoxDecoration(
                color: added ? palette.accentTint : palette.card,
                borderRadius: BorderRadius.circular(12 * s),
                border: Border.all(
                  color: added ? palette.accentBorder : palette.border,
                  width: added ? 1.4 : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    added ? Icons.check_rounded : Icons.add_rounded,
                    size: 16 * s,
                    color: palette.accent,
                  ),
                  SizedBox(width: 6 * s),
                  Flexible(
                    child: Text(
                      label,
                      style: GymTypography.body(
                        color: palette.text,
                        fontSize: 13 * s,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
