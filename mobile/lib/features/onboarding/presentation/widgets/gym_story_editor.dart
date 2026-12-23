import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';

class GymStoryEditor extends StatefulWidget {
  const GymStoryEditor({required this.initialText, super.key});

  final String initialText;

  @override
  State<GymStoryEditor> createState() => _GymStoryEditorState();
}

class _GymStoryEditorState extends State<GymStoryEditor> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _storyTextField(BuildContext context, {required bool expands}) {
    final colors = context.gym;
    return TextField(
      key: const ValueKey('onboarding-gym-story'),
      controller: _controller,
      autofocus: true,
      expands: expands,
      minLines: expands ? null : 5,
      maxLines: null,
      maxLength: 1500,
      keyboardType: TextInputType.multiline,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.newline,
      textAlignVertical: TextAlignVertical.top,
      onChanged: (_) => setState(() {}),
      style: GymTypography.body(color: colors.text, fontSize: 15, height: 1.5),
      decoration: InputDecoration(
        hintText:
            'I have been training for...\nI can work out on...\nI enjoy...',
        hintStyle: GymTypography.body(
          color: colors.muted,
          fontSize: 15,
          height: 1.5,
        ),
        filled: true,
        fillColor: colors.card,
        contentPadding: const EdgeInsets.all(18),
        counterText: '',
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: colors.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: colors.accent, width: 1.5),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final useScrollingLayout =
                    constraints.maxHeight < 560 ||
                    MediaQuery.textScalerOf(context).scale(1) > 1.2;
                final content = Column(
                  mainAxisSize: useScrollingLayout
                      ? MainAxisSize.min
                      : MainAxisSize.max,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          key: const ValueKey('onboarding-story-editor-cancel'),
                          onPressed: () => Navigator.of(context).pop(),
                          tooltip: 'Cancel editing',
                          style: IconButton.styleFrom(
                            backgroundColor: colors.card,
                            foregroundColor: colors.text,
                            side: BorderSide(color: colors.hairline),
                          ),
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'YOUR TRAINING STORY',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GymTypography.display(
                              color: colors.text,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'What should your coach know?',
                      style: GymTypography.display(
                        color: colors.text,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Share your experience, schedule, and preferences in your own words.',
                      style: GymTypography.body(
                        color: colors.muted,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (useScrollingLayout)
                      _storyTextField(context, expands: false)
                    else
                      Expanded(child: _storyTextField(context, expands: true)),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        '${_controller.text.length} / 1500',
                        style: GymTypography.body(
                          color: colors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: double.infinity,
                        minHeight: 52,
                      ),
                      child: FilledButton(
                        key: const ValueKey('onboarding-story-editor-done'),
                        onPressed: () =>
                            Navigator.of(context).pop(_controller.text.trim()),
                        style: FilledButton.styleFrom(
                          backgroundColor: colors.accent,
                          foregroundColor: Colors.white,
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                        ),
                        child: Text(
                          'DONE',
                          textAlign: TextAlign.center,
                          style: GymTypography.display(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
                if (useScrollingLayout) {
                  return SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                    child: content,
                  );
                }
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                  child: content,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
