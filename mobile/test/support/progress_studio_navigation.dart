import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Exercise the actual route to workout history/record selection from Progress.
Future<void> openProgressHistory(WidgetTester tester) async {
  final tab = find.byKey(const Key('progress-studio-history'));
  final scroll = find
      .descendant(
        of: find.byKey(const Key('progress-screen')),
        matching: find.byType(Scrollable),
      )
      .first;
  await tester.scrollUntilVisible(tab.hitTestable(), -200, scrollable: scroll);
  await tester.tap(tab);
  await tester.pumpAndSettle();
}
