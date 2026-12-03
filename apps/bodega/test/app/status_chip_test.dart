import 'dart:math';

import 'package:bodega/app/shared/widgets/status_chip.dart';
import 'package:bodega/device/theme/color.dart';
import 'package:bodega/device/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump.dart';

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

void main() {
  // F-30: the grey "Closed" chip was hard to read in the light theme.
  testWidgets('every chip reads at WCAG AA, in both themes', (tester) async {
    for (final theme in [AppTheme.getLightTheme(), AppTheme.getDarkTheme()]) {
      final colors = theme.colorScheme;
      for (final color in [
        AppColor.statusTested,
        AppColor.statusUntested,
        AppColor.statusFlaky,
        colors.primary,
        colors.error,
      ]) {
        await tester.pumpWidget(
          wrapApp(
            Scaffold(body: StatusChip(label: 'Closed', color: color)),
            theme: theme,
          ),
        );
        // MaterialApp animates a change of theme.
        await tester.pumpAndSettle();
        final label = tester.widget<Text>(find.text('Closed')).style!.color!;
        final fill = Color.alphaBlend(
          color.withValues(alpha: 0.16),
          colors.surface,
        );
        expect(
          _contrast(label, fill),
          greaterThanOrEqualTo(4.5),
          reason: '$color in ${colors.brightness}',
        );
      }
    }
  });
}
