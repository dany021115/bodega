import 'package:bodega/app/shared/widgets/tap_target.dart';
import 'package:bodega/device/theme/radius.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// Switches the library between its grid and its list. A segmented
/// control (AD4).
class ViewToggle extends StatelessWidget {
  final bool isGrid;
  final ValueChanged<bool> onChanged;

  const ViewToggle({super.key, required this.isGrid, required this.onChanged});

  Widget _option(
    BuildContext context, {
    required IconData icon,
    required String tooltip,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final colors = Theme.of(context).colorScheme;

    // KA2: the tooltip's text is also the node's name.
    return TapTarget(
      label: tooltip,
      selected: selected,
      onTap: onTap,
      child: Ink(
        decoration: BoxDecoration(
          color: selected ? colors.surface : null,
          borderRadius: AppRadius.xlBorder,
        ),
        child: InkWell(
          borderRadius: AppRadius.xlBorder,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 5,
            ),
            child: Icon(
              icon,
              size: 18,
              color: selected ? colors.onSurface : colors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: AppRadius.xlBorder,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _option(
              context,
              icon: Icons.grid_view_rounded,
              tooltip: l10n.viewGrid,
              selected: isGrid,
              onTap: () => onChanged(true),
            ),
            _option(
              context,
              icon: Icons.view_list_rounded,
              tooltip: l10n.viewList,
              selected: !isGrid,
              onTap: () => onChanged(false),
            ),
          ],
        ),
      ),
    );
  }
}
