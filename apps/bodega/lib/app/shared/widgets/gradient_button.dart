import 'package:bodega/app/shared/widgets/focus_ring.dart';
import 'package:bodega/device/theme/radius.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:flutter/material.dart';

/// The main action of a view, filled with the accent (AD4). Without [onPressed] it
/// is disabled, and it looks so.
class GradientButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final enabled = onPressed != null;
    final foreground = enabled ? colors.onPrimary : colors.onSurfaceVariant;

    // KA3: its own node, named once, so it never joins a dialog's header.
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: label,
      onTap: enabled ? onPressed : null,
      excludeSemantics: true,
      child: FocusRing(
        borderRadius: AppRadius.xlBorder,
        child: Material(
          color: Colors.transparent,
          borderRadius: AppRadius.xlBorder,
          child: Ink(
            decoration: BoxDecoration(
              color: enabled ? colors.primary : colors.surfaceContainerHighest,
              borderRadius: AppRadius.xlBorder,
            ),
            child: InkWell(
              borderRadius: AppRadius.xlBorder,
              onTap: onPressed,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 16, color: foreground),
                      const SizedBox(width: AppSpacing.sm),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle(context).body?.copyWith(
                          color: foreground,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
