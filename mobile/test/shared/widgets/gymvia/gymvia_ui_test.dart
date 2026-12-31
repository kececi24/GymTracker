import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/shared/widgets/gymvia/gymvia_ui.dart';

Widget _app(Widget child, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    theme: buildGymTheme(brightness),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('GymVia shared Flutter primitives', () {
    testWidgets('TactilePressable fires onTap and respects enabled=false', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TactilePressable(
                onTap: () => taps++,
                child: const Text('Active CTA'),
              ),
              TactilePressable(
                enabled: false,
                onTap: () => taps++,
                child: const Text('Disabled CTA'),
              ),
            ],
          ),
        ),
      );

      await tester.tap(find.text('Active CTA'));
      await tester.pumpAndSettle();
      expect(taps, 1);

      await tester.tap(find.text('Disabled CTA'));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('GymViaCard renders highlighted state and handles onTap', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        _app(
          GymViaCard(
            highlighted: true,
            onTap: () => tapped = true,
            child: const Text('Hero Card'),
          ),
        ),
      );

      expect(find.text('Hero Card'), findsOneWidget);
      await tester.tap(find.text('Hero Card'));
      await tester.pumpAndSettle();
      expect(tapped, isTrue);
    });

    testWidgets('GymViaSegmentedPill switches selection and preserves keys', (
      tester,
    ) async {
      var selected = 8;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) => GymViaSegmentedPill<int>(
              selected: selected,
              onSelected: (v) => setState(() => selected = v),
              options: const [
                GymViaPillOption(
                  value: 4,
                  label: '4W',
                  key: Key('progress-period-4'),
                ),
                GymViaPillOption(
                  value: 8,
                  label: '8W',
                  key: Key('progress-period-8'),
                ),
                GymViaPillOption(
                  value: 12,
                  label: '12W',
                  key: Key('progress-period-12'),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('progress-period-8')), findsOneWidget);
      await tester.tap(find.byKey(const Key('progress-period-12')));
      await tester.pumpAndSettle();
      expect(selected, 12);
    });

    testWidgets('GymViaDeltaBadge renders all tones in light and dark modes', (
      tester,
    ) async {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        await tester.pumpWidget(
          _app(
            const Wrap(
              spacing: 8,
              children: [
                GymViaDeltaBadge(
                  label: '+24%',
                  icon: Icons.arrow_drop_up_rounded,
                  tone: GymViaBadgeTone.solidAccent,
                ),
                GymViaDeltaBadge(
                  label: '+10 kg PR',
                  icon: Icons.star_rounded,
                  tone: GymViaBadgeTone.gold,
                ),
                GymViaDeltaBadge(
                  label: '-1.4 kg',
                  tone: GymViaBadgeTone.softAccent,
                ),
                GymViaDeltaBadge(
                  label: '1 Pending',
                  tone: GymViaBadgeTone.warning,
                ),
              ],
            ),
            brightness: brightness,
          ),
        );
        expect(find.text('+24%'), findsOneWidget);
        expect(find.text('+10 kg PR'), findsOneWidget);
        expect(find.text('-1.4 kg'), findsOneWidget);
        expect(find.text('1 Pending'), findsOneWidget);
      }
    });
  });
}
