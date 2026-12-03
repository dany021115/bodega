import 'dart:math';

import 'package:bodega/device/theme/radius.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:flutter/material.dart';

class StatusChip extends StatelessWidget {
  final String label;
  final Color color;

  const StatusChip({super.key, required this.label, required this.color});

  /// F-30: [color] for the label, moved toward [text] until it reads at WCAG
  /// AA (4.5:1) on [background]: the grey of "Closed" was 2.6:1 on white.
  static Color labelColor(Color color, Color background, Color text) {
    double contrast(Color a, Color b) {
      final (x, y) = (a.computeLuminance(), b.computeLuminance());
      return (max(x, y) + 0.05) / (min(x, y) + 0.05);
    }

    var label = color;
    for (var t = 0.1; contrast(label, background) < 4.5 && t < 1; t += 0.1) {
      label = Color.lerp(color, text, t)!;
    }
    return label;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fill = color.withValues(alpha: 0.16);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(color: fill, borderRadius: AppRadius.xsBorder),
      child: Text(
        label,
        style: AppTextStyle(context).label?.copyWith(
          color: labelColor(
            color,
            Color.alphaBlend(fill, colors.surface),
            colors.onSurface,
          ),
        ),
      ),
    );
  }
}
