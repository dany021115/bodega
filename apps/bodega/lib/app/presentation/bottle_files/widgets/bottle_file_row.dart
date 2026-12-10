import 'package:bodega/app/shared/widgets/status_chip.dart';
import 'package:bodega/device/theme/color.dart';
import 'package:bodega/device/theme/radius.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/domain/entities/bottle_file.dart';
import 'package:flutter/material.dart';

/// One entry of the bottle's file browser (BF7): a folder opens with [onTap],
/// a link has only its [note], and a program its [actions].
class BottleFileRow extends StatelessWidget {
  final BottleFile file;

  /// A line under the name: the folder of a search result, or why a link
  /// does not open.
  final String? note;

  /// A tag under the name, as "In the bottle" (BF10).
  final String? tag;
  final VoidCallback? onTap;
  final List<Widget> actions;

  const BottleFileRow({
    super.key,
    required this.file,
    this.note,
    this.tag,
    this.onTap,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final styles = AppTextStyle(context);
    final colors = Theme.of(context).colorScheme;
    final link = file.kind == BottleFileKind.link;
    final icon = switch (file.kind) {
      BottleFileKind.folder => Icons.folder_rounded,
      BottleFileKind.link => Icons.folder_shared_outlined,
      BottleFileKind.exe => Icons.apps_rounded,
    };

    final content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(
              icon,
              size: 20,
              color: link ? colors.onSurfaceVariant : colors.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: link ? styles.bodySecondary : styles.body,
                ),
                if (note case final note?)
                  Text(
                    note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: styles.caption,
                  ),
                if (tag case final tag?)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: StatusChip(label: tag, color: AppColor.statusTested),
                  ),
              ],
            ),
          ),
          for (final action in actions) ...[
            const SizedBox(width: AppSpacing.sm),
            action,
          ],
          if (onTap != null)
            ExcludeSemantics(
              child: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );

    if (onTap == null) return content;
    // The row's text names it: a button, so macOS reads it as one.
    return Semantics(
      button: true,
      container: true,
      child: InkWell(
        borderRadius: AppRadius.smBorder,
        onTap: onTap,
        child: content,
      ),
    );
  }
}
