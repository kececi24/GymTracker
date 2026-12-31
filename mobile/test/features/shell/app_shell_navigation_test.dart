import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_palette_provider.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/shell/dashboard_bottom_navigation.dart';
import 'package:gymtracker/features/shell/gymvia_shell_header.dart';
import 'package:gymtracker/shared/rive/rive_theme_orb_button.dart';

Widget _shellTestFrame({
  required Widget child,
  ProviderContainer? container,
  double textScale = 1.0,
  Size size = const Size(393, 852),
}) {
  final app = MaterialApp(
    theme: buildGymTheme(Brightness.light, palette: GymViaPalette.electricMint),
    builder: (context, home) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(size: size, textScaler: TextScaler.linear(textScale)),
      child: home!,
    ),
    home: child,
  );
  if (container != null) {
    return UncontrolledProviderScope(container: container, child: app);
  }
  return ProviderScope(child: app);
}

void main() {
  group('PR 2 Shell Header & Floating 5-Tab Pill Dock', () {
    testWidgets(
      'renders 5 dock tabs (Train visually, Workout key) + header Biceps, Orb, Friends & Profile with >= 48dp touch targets',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        var selected = 0;
        await tester.pumpWidget(
          _shellTestFrame(
            child: StatefulBuilder(
              builder: (context, setState) => Scaffold(
                body: Column(
                  children: [
                    GymViaShellHeader(
                      title: selected == 6
                          ? 'Profile'
                          : selected == 5
                          ? 'Friends'
                          : 'GymVia',
                      isFriendsSelected: selected == 5,
                      isProfileSelected: selected == 6,
                      onTapHome: () => setState(() => selected = 0),
                      onTapFriends: () => setState(() => selected = 5),
                      onTapProfile: () => setState(() => selected = 6),
                    ),
                    const Expanded(child: SizedBox()),
                  ],
                ),
                bottomNavigationBar: DashboardBottomNavigationBar(
                  selectedIndex: selected,
                  onDestinationSelected: (i) => setState(() => selected = i),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Center tab displays "Train" visually while preserving dashboard-nav-Workout key.
        expect(find.text('Train'), findsOneWidget);
        expect(find.text('Coach'), findsOneWidget);

        for (final keyLabel in [
          'Home',
          'Progress',
          'Workout',
          'Plan',
          'Coach',
          'Friends',
          'Profile',
        ]) {
          final finder = find.byKey(Key('dashboard-nav-$keyLabel'));
          expect(finder, findsOneWidget);
          final size = tester.getSize(finder);
          expect(
            size.width,
            greaterThanOrEqualTo(48),
            reason: '$keyLabel width < 48dp',
          );
          expect(
            size.height,
            greaterThanOrEqualTo(48),
            reason: '$keyLabel height < 48dp',
          );
        }

        // Activate the dock the way TalkBack/VoiceOver do, not via hit testing.
        tester.semantics.tap(find.semantics.byLabel('Coach'));
        await tester.pumpAndSettle();
        expect(selected, 4);

        // Navigating to Profile & Friends via header, then back to Home via brand emblem.
        await tester.tap(find.byKey(const Key('dashboard-nav-Profile')));
        await tester.pumpAndSettle();
        expect(selected, 6);
        expect(find.text('Profile'), findsOneWidget);

        await tester.tap(find.byKey(const Key('dashboard-nav-Friends')));
        await tester.pumpAndSettle();
        expect(selected, 5);
        expect(find.text('Friends'), findsOneWidget);

        await tester.tap(find.bySemanticsLabel('GymVia Home'));
        await tester.pumpAndSettle();
        expect(selected, 0);
      },
    );

    testWidgets('RiveThemeOrbButton in header cycles live palette', (
      tester,
    ) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        _shellTestFrame(
          container: container,
          child: Scaffold(
            body: GymViaShellHeader(
              title: 'GymVia',
              isFriendsSelected: false,
              isProfileSelected: false,
              onTapHome: () {},
              onTapFriends: () {},
              onTapProfile: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      expect(container.read(gymPaletteProvider), GymViaPalette.electricMint);
      final bounds = tester.getRect(find.byType(RiveThemeOrbButton));
      expect(bounds.width, greaterThanOrEqualTo(48));
      expect(bounds.height, greaterThanOrEqualTo(48));
      await tester.tapAt(bounds.topLeft + const Offset(3, 3));
      await tester.pump();
      expect(container.read(gymPaletteProvider), GymViaPalette.coralFlame);
    });

    testWidgets(
      'renders header and floating 5-tab dock cleanly at 200% text scale',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _shellTestFrame(
            textScale: 2.0,
            child: Scaffold(
              body: Column(
                children: [
                  GymViaShellHeader(
                    title: 'Progress',
                    isFriendsSelected: false,
                    isProfileSelected: false,
                    onTapHome: () {},
                    onTapFriends: () {},
                    onTapProfile: () {},
                  ),
                  const Expanded(child: SizedBox()),
                ],
              ),
              bottomNavigationBar: DashboardBottomNavigationBar(
                selectedIndex: 2,
                onDestinationSelected: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'gliding dock pill tracks active tab and hides cleanly on Profile/Friends',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        var selected = 0;
        await tester.pumpWidget(
          _shellTestFrame(
            child: StatefulBuilder(
              builder: (context, setState) => Scaffold(
                extendBody: true,
                body: const SizedBox.expand(),
                bottomNavigationBar: DashboardBottomNavigationBar(
                  selectedIndex: selected,
                  onDestinationSelected: (i) => setState(() => selected = i),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        AnimatedPositioned pill() =>
            tester.widget<AnimatedPositioned>(find.byType(AnimatedPositioned));
        AnimatedOpacity pillOpacity() =>
            tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));

        expect(pill().left, 0.0);
        expect(pillOpacity().opacity, 1.0);

        // Tap Coach (index 4) -> pill glides to rightmost slot
        await tester.tap(find.byKey(const Key('dashboard-nav-Coach')));
        await tester.pumpAndSettle();
        expect(selected, 4);
        expect(pill().left, greaterThan(200));
        expect(pillOpacity().opacity, 1.0);

        // Simulate switching to Profile (index 6) -> pill fades out cleanly
        await tester.pumpWidget(
          _shellTestFrame(
            child: Scaffold(
              extendBody: true,
              body: const SizedBox.expand(),
              bottomNavigationBar: DashboardBottomNavigationBar(
                selectedIndex: 6,
                onDestinationSelected: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(pillOpacity().opacity, 0.0);
      },
    );
  });
}
