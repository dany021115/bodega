import 'package:bodega/device/theme/theme.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  for (final (name, theme, accent) in [
    ('light', AppTheme.getLightTheme(), const Color(0xFF007AFF)),
    ('dark', AppTheme.getDarkTheme(), const Color(0xFF0A84FF)),
  ]) {
    final colors = theme.colorScheme;

    test('AD1 the $name accent is the system blue, and the only one', () {
      expect(colors.primary, accent);
      expect(colors.secondary, accent);
      expect(colors.tertiary, accent);
    });

    test('AD3 $name text reads on every surface', () {
      for (final surface in [
        colors.surface,
        colors.surfaceContainerLow,
        colors.surfaceContainer,
        colors.surfaceContainerHigh,
        colors.surfaceContainerHighest,
      ]) {
        for (final text in [colors.onSurface, colors.onSurfaceVariant]) {
          expect(
            _contrast(text, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$text on $surface',
          );
        }
      }
      expect(_contrast(colors.onPrimary, colors.primary), greaterThan(3));
    });

    testWidgets('AD4 $name push buttons are capsules of 28 px', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Column(
              children: [
                FilledButton(onPressed: () {}, child: const Text('a')),
                OutlinedButton(onPressed: () {}, child: const Text('b')),
                TextButton(onPressed: () {}, child: const Text('c')),
              ],
            ),
          ),
        ),
      );
      for (final type in [FilledButton, OutlinedButton, TextButton]) {
        final button = find.byType(type);
        expect(tester.getSize(button).height, 28, reason: '$type');
        final material = tester.widget<Material>(
          find.descendant(of: button, matching: find.byType(Material)).first,
        );
        expect(material.shape, isA<StadiumBorder>(), reason: '$type');
      }
    });
  }

  testWidgets('AD2 text has the sizes of macOS', (tester) async {
    late AppTextStyle styles;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            styles = AppTextStyle(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(
      [
        styles.screenTitle,
        styles.sectionTitle,
        styles.body,
        styles.caption,
      ].map((style) => style?.fontSize),
      [26, 17, 13, 11],
    );
  });
}
