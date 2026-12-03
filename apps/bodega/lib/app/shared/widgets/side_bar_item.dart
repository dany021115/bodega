import 'package:bodega/app/shared/widgets/tap_target.dart';
import 'package:bodega/device/theme/radius.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:flutter/material.dart';

class SideBarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final bool expanded;
  final VoidCallback onTap;

  const SideBarItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.expanded,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = selected ? colors.onPrimary : colors.onSurface;

    final content = Row(
      mainAxisAlignment: expanded
          ? MainAxisAlignment.start
          : MainAxisAlignment.center,
      children: [
        Icon(icon, size: 18, color: selected ? foreground : colors.primary),
        if (expanded) ...[
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle(context).body?.copyWith(
                color: foreground,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ],
    );

    // KA3: named once; the compact bar shows no text, so it gets a tooltip.
    return TapTarget(
      label: label,
      selected: selected,
      onTap: onTap,
      tooltip: !expanded,
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.smBorder,
        child: Ink(
          decoration: BoxDecoration(
            color: selected ? colors.primary : null,
            borderRadius: AppRadius.smBorder,
          ),
          child: InkWell(
            borderRadius: AppRadius.smBorder,
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(
                // The compact bar only fits an icon and a small padding.
                horizontal: expanded ? AppSpacing.md : AppSpacing.sm,
                vertical: 7,
              ),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
