import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../data/onboarding_options.dart';
import '../widgets/onboarding_widgets.dart';

class GymStoryStepScreen extends StatelessWidget {
  const GymStoryStepScreen({
    required this.firstName,
    required this.story,
    required this.scale,
    required this.onPromptSelected,
    required this.onOpenEditor,
    super.key,
  });

  final String firstName;
  final String story;
  final double scale;
  final ValueChanged<String> onPromptSelected;
  final VoidCallback onOpenEditor;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final s = scale;
    final trimmedStory = story.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepTitle(
          eyebrow: 'Optional \u00b7 AI Coach',
          title: 'Tell your coach',
          subtitle: 'Share a little about your training so future suggestions fit you better. You can skip this step.',
          scale: s,
        ),
        SizedBox(height: 16 * s),
        Container(
          padding: EdgeInsets.all(16 * s),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [colors.card, colors.accent.withValues(alpha: .07)],
            ),
            borderRadius: BorderRadius.circular(20 * s),
            border: Border.all(color: colors.hairline),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: .88, end: 1),
                duration: MediaQuery.of(context).disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 500),
                curve: Curves.easeOutBack,
                builder: (context, value, child) =>
                    Transform.scale(scale: value, child: child),
                child: SizedBox(
                  width: 62 * s,
                  height: 62 * s,
                  child: Stack(
                    children: [
                      Container(
                        width: 56 * s,
                        height: 56 * s,
                        padding: EdgeInsets.all(8 * s),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.accent.withValues(alpha: .12),
                          border: Border.all(
                            color: colors.accent.withValues(alpha: .45),
                          ),
                        ),
                        child: Image.asset(
                          'assets/images/biceps_logo.webp',
                          fit: BoxFit.contain,
                        ),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 23 * s,
                          height: 23 * s,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: colors.accent,
                            border: Border.all(
                              color: colors.card,
                              width: 2 * s,
                            ),
                          ),
                          child: Icon(
                            Icons.chat_bubble_outline_rounded,
                            color: Colors.white,
                            size: 12 * s,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: 12 * s),
              Expanded(
                child: Text(
                  "Let's personalize your training, $firstName.",
                  style: GymTypography.display(
                    color: colors.text,
                    fontSize: 18 * s,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 16 * s),
        Text('QUICK PROMPTS', style: onboardingLabelStyle(context, s)),
        SizedBox(height: 8 * s),
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8 * s,
            runSpacing: 8 * s,
            children: [
              for (var i = 0; i < gymStoryPromptChips.length; i++)
                _PromptCard(
                  index: i,
                  scale: s,
                  added: trimmedStory.contains(gymStoryPromptChips[i].$2),
                  onTap: () => onPromptSelected(gymStoryPromptChips[i].$2),
                ),
            ],
          ),
        ),
        SizedBox(height: 6 * s),
        Semantics(
          button: true,
          label: trimmedStory.isEmpty
              ? 'Write your training story'
              : 'Edit your training story',
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: const ValueKey('onboarding-story-open-editor'),
              onTap: onOpenEditor,
              borderRadius: BorderRadius.circular(18 * s),
              child: Container(
                width: double.infinity,
                constraints: BoxConstraints(minHeight: 155 * 1.75 * s),
                padding: EdgeInsets.all(18 * s),
                decoration: onboardingCardDecoration(
                  context,
                  radius: 18 * s,
                  scale: s,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trimmedStory.isEmpty ? 'WRITE YOUR STORY' : 'YOUR STORY',
                      style: GymTypography.display(
                        color: colors.accent,
                        fontSize: 18 * s,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 12 * s),
                    Text(
                      trimmedStory.isEmpty
                          ? 'Tap to write about your training in your own words.'
                          : trimmedStory,
                      maxLines: trimmedStory.isEmpty ? 3 : 7,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.body(
                        color: trimmedStory.isEmpty
                            ? colors.muted
                            : colors.text,
                        fontSize: 14 * s,
                        height: 1.45,
                      ),
                    ),
                    if (trimmedStory.isNotEmpty) ...[
                      SizedBox(height: 8 * s),
                      Text(
                        'Tap to edit',
                        style: GymTypography.body(
                          color: colors.accent,
                          fontSize: 11 * s,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PromptCard extends StatelessWidget {
  const _PromptCard({
    required this.index,
    required this.scale,
    required this.added,
    required this.onTap,
  });

  final int index;
  final double scale;
  final bool added;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final s = scale;
    return Semantics(
      button: true,
      selected: added,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('onboarding-story-chip-$index'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            constraints: const BoxConstraints(minHeight: 48),
            padding: EdgeInsets.symmetric(horizontal: 14 * s, vertical: 8 * s),
            decoration: BoxDecoration(
              color: added ? colors.accent.withValues(alpha: .13) : colors.card,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: added ? colors.accent : colors.hairline,
              ),
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                gymStoryPromptChips[index].$1,
                maxLines: 2,
                softWrap: true,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: GymTypography.body(
                  color: added ? colors.accent : colors.text,
                  fontSize: 12 * s,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
