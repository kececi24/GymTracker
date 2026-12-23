import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';

class ExerciseIllustrationPanel extends StatelessWidget {
  const ExerciseIllustrationPanel({
    required this.exerciseName,
    required this.illustration,
    super.key,
  });

  final String exerciseName;
  final String illustration;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Column(
      key: const Key('exercise-illustrations'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final pose in [1, 2]) ...[
              if (pose > 1) const SizedBox(width: 8),
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDFDFD),
                    border: Border.all(color: colors.hairline),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Image.asset(
                        'assets/exercise_illustrations/$illustration-$pose.webp',
                        fit: BoxFit.contain,
                        semanticLabel:
                            '$exerciseName demonstration, pose $pose of 2',
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                scrollable: true,
                title: const Text('Illustration credits'),
                content: const Text(
                  'Everkinetic exercise illustrations, resized and converted '
                  'to WebP under Creative Commons Attribution-ShareAlike 4.0.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => launchUrl(
                      Uri.https(
                        'github.com',
                        '/everkinetic/data/tree/446bb9a3d0c3beb6b84f7c9d77dfc8af707a2ab6',
                      ),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: const Text('Source'),
                  ),
                  TextButton(
                    onPressed: () => launchUrl(
                      Uri.https('creativecommons.org', '/licenses/by-sa/4.0/'),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: const Text('License'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ),
            child: Text(
              'Everkinetic · CC BY-SA 4.0',
              style: GymTypography.body(fontSize: 12),
            ),
          ),
        ),
      ],
    );
  }
}
