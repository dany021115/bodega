import 'package:bodega/app/shared/widgets/focus_ring.dart';
import 'package:bodega/app/shared/widgets/gradient_button.dart';
import 'package:bodega/device/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/pump.dart';

/// The ring a [FocusRing] paints now, or null.
Border? ringOf(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find
        .descendant(
          of: find.byType(FocusRing),
          matching: find.byType(DecoratedBox),
        )
        .first,
  );
  return (box.decoration as BoxDecoration).border as Border?;
}

void main() {
  test('focus shows in both themes: the accent at 35%, and a 2 px ring on '
      'the standard buttons (KA6)', () {
    for (final theme in [AppTheme.getDarkTheme(), AppTheme.getLightTheme()]) {
      final primary = theme.colorScheme.primary;
      expect(theme.focusColor.a, greaterThanOrEqualTo(0.3));
      expect(
        theme.focusColor.withValues(alpha: 1),
        primary.withValues(alpha: 1),
      );
      for (final style in [
        theme.textButtonTheme.style,
        theme.filledButtonTheme.style,
        theme.outlinedButtonTheme.style,
        theme.iconButtonTheme.style,
      ]) {
        final focused = style!.side!.resolve({WidgetState.focused});
        expect(focused?.width, 2);
        expect(focused?.color, theme.colorScheme.onSurface);
        expect(style.side!.resolve({})?.width ?? 0, lessThan(2));
      }
    }
  });

  testWidgets('a filled button shows a ring when Tab reaches it, and a click '
      'leaves none (KA6)', (tester) async {
    await tester.pumpWidget(
      wrapApp(
        Scaffold(
          body: Center(
            child: GradientButton(label: 'Create bottle', onPressed: () {}),
          ),
        ),
      ),
    );
    expect(ringOf(tester), isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(ringOf(tester)?.top.width, 2);

    // A click moves the app to the mouse's way: no ring.
    await tester.tap(find.text('Create bottle'));
    await tester.pump();
    expect(ringOf(tester), isNull);
  });

  group('the page keys (KA7)', () {
    /// As the app's router: a page inside the shell, beside the side bar, with
    /// a panel that scrolls on its own.
    GoRouter router() => GoRouter(
      routes: [
        ShellRoute(
          builder: (context, state, child) => Scaffold(
            body: Row(
              children: [
                TextButton(onPressed: () {}, child: const Text('Side bar')),
                Expanded(child: child),
              ],
            ),
          ),
          routes: [
            GoRoute(
              path: '/',
              pageBuilder: (context, state) => NoTransitionPage(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          const TextField(),
                          Expanded(
                            child: ListView(
                              key: const Key('page'),
                              primary: true,
                              children: [
                                for (var i = 0; i < 100; i++)
                                  SizedBox(height: 50, child: Text('$i')),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        key: const Key('panel'),
                        children: const [SizedBox(height: 5000)],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );

    ScrollPosition position(WidgetTester tester, String key) => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(Scrollable),
          ),
        )
        .position;

    testWidgets('scroll the page, not the panel, with nothing focused, inside '
        'the shell', (tester) async {
      await tester.pumpWidget(wrapRouter(router()));
      await tester.pumpAndSettle();
      final page = position(tester, 'page');
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(page.pixels, greaterThan(page.viewportDimension / 2));
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect(page.pixels, page.maxScrollExtent);
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      expect(page.pixels, 0);
      expect(position(tester, 'panel').pixels, 0);
    }, variant: TargetPlatformVariant.desktop());

    testWidgets('a focused text field keeps Home and End', (tester) async {
      await tester.pumpWidget(wrapRouter(router()));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'portal');
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect(position(tester, 'page').pixels, 0);
      expect(find.text('portal'), findsOneWidget);
    }, variant: TargetPlatformVariant.desktop());
  });
}
