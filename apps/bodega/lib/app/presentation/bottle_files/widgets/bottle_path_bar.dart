import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// The up button and the breadcrumb of the bottle's file browser (BF7): each
/// part of the path opens its folder, the last one again, to see what
/// changed.
class BottlePathBar extends StatelessWidget {
  /// From `C:\` to the folder shown.
  final List<String> crumbs;
  final ValueChanged<String> onOpen;

  /// Null at `C:\`.
  final VoidCallback? onUp;

  const BottlePathBar({
    super.key,
    required this.crumbs,
    required this.onOpen,
    required this.onUp,
  });

  @override
  Widget build(BuildContext context) {
    final up = context.l10n.bottleFilesUp;
    final colors = Theme.of(context).colorScheme;

    return Row(
      children: [
        IconButton(
          tooltip: up,
          // KA2: the tooltip is not the name on macOS.
          icon: Icon(Icons.arrow_upward_rounded, semanticLabel: up),
          onPressed: onUp,
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          // The end of a long path is what matters: it starts scrolled there.
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: Row(
              children: [
                for (final (index, crumb) in crumbs.indexed) ...[
                  if (index > 0)
                    ExcludeSemantics(
                      child: Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  TextButton(
                    onPressed: () => onOpen(crumb),
                    // A drive and folder names: the disk's, never translated.
                    child: Text(index == 0 ? 'C:' : crumb.split(r'\').last),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
