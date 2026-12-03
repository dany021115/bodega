import 'package:bodega/device/theme/color.dart';
import 'package:bodega/device/theme/radius.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/domain/entities/bottle.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// A bottle in the sidebar: its name and apps count or, when compact, its
/// first letters.
class BottleRow extends StatelessWidget {
  final Bottle bottle;
  final bool selected;
  final bool isOpen;
  final bool expanded;

  /// Null while the library loads, so that the count isn't shown as 0.
  final int? appCount;
  final VoidCallback onTap;

  const BottleRow({
    super.key,
    required this.bottle,
    required this.selected,
    required this.isOpen,
    required this.expanded,
    required this.onTap,
    this.appCount,
  });

  /// The `state` of the label and the tooltip, a `select` in the ARBs:
  /// `incomplete`, `open`, or `closed`, which their `other` branch words.
  String get _state => !bottle.ready
      ? 'incomplete'
      : isOpen
      ? 'open'
      : 'closed';

  /// "primera" as "Pr": the compact sidebar's mark of a bottle.
  static String _initials(String name) =>
      name.length < 2 ? name.toUpperCase() : name[0].toUpperCase() + name[1];

  @override
  Widget build(BuildContext context) {
    final styles = AppTextStyle(context);
    final colors = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final foreground = selected ? colors.onPrimary : colors.onSurface;
    final count = appCount;

    final mark = bottle.ready
        ? Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: isOpen ? AppColor.statusTested : Colors.transparent,
              shape: BoxShape.circle,
            ),
          )
        : const Icon(
            Icons.warning_amber_rounded,
            size: 14,
            color: AppColor.statusFlaky,
          );

    return Semantics(
      button: true,
      selected: selected,
      label: l10n.bottleRowLabel(bottle.name, _state),
      // The tap is the node's own: excludeSemantics drops the InkWell's.
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: expanded ? '' : l10n.bottleRowTooltip(bottle.name, _state),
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
                  horizontal: expanded ? AppSpacing.md : AppSpacing.sm,
                  vertical: 7,
                ),
                child: expanded
                    ? Row(
                        children: [
                          Icon(
                            Icons.wine_bar_rounded,
                            size: 18,
                            color: foreground,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Text(
                              bottle.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: styles.body?.copyWith(
                                color: foreground,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          if (count != null) ...[
                            Text(
                              l10n.bottleAppCount(count),
                              style: styles.caption?.copyWith(
                                color: selected ? foreground : null,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                          ],
                          mark,
                        ],
                      )
                    // F-19: its first letters, so two bottles look apart.
                    : Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            height: 20,
                            child: Center(
                              child: Text(
                                _initials(bottle.name),
                                style: styles.body?.copyWith(
                                  color: foreground,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          Positioned(right: 0, top: 0, child: mark),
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
