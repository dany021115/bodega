import 'package:bodega/app/shared/widgets/gradient_button.dart';
import 'package:bodega/device/theme/radius.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// What a bottle without applications shows in their place.
class BottleEmptyApps extends StatelessWidget {
  final VoidCallback? onAdd;

  const BottleEmptyApps({super.key, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: colors.primary,
              borderRadius: AppRadius.lgBorder,
            ),
            child: ExcludeSemantics(
              child: Icon(
                Icons.add_box_outlined,
                size: 36,
                color: colors.onPrimary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            l10n.bottleEmptyTitle,
            style: styles.sectionTitle,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.bottleEmptyMessage,
            style: styles.bodySecondary,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xxl),
          // KA4: not the header's "Add app" again, for a screen reader.
          GradientButton(
            label: l10n.bottleEmptyAddFirst,
            icon: Icons.add_rounded,
            onPressed: onAdd,
          ),
        ],
      ),
    );
  }
}
