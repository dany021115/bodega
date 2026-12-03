import 'package:bodega/device/theme/radius.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:flutter/material.dart';

/// A group of rows as System Settings draws them: rounded, one surface, with
/// hairlines between its rows (AD9).
class SettingsGroup extends StatelessWidget {
  final String? title;

  /// Small print under the group.
  final String? footer;
  final List<Widget> children;

  const SettingsGroup({
    super.key,
    this.title,
    this.footer,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final styles = AppTextStyle(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title case final title?)
          Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.md,
              bottom: AppSpacing.sm,
            ),
            child: Text(title, style: styles.subsectionTitle),
          ),
        Material(
          // Over whatever it is on, a page or a dialog, so it shows on both.
          color: colors.onSurface.withValues(alpha: 0.05),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.mdBorder,
            side: BorderSide(color: colors.outline.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, child) in children.indexed) ...[
                if (index > 0)
                  Divider(
                    indent: AppSpacing.md,
                    endIndent: AppSpacing.md,
                    color: colors.outline.withValues(alpha: 0.35),
                  ),
                child,
              ],
            ],
          ),
        ),
        if (footer case final footer?)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              0,
            ),
            child: Text(footer, style: styles.caption),
          ),
      ],
    );
  }
}

/// A row of a [SettingsGroup]: what it is at the left, its control at the
/// right, and [below] what needs the whole width.
class SettingsRow extends StatelessWidget {
  final Widget? leading;
  final String title;
  final List<String> notes;
  final Widget? trailing;
  final List<Widget> below;
  final VoidCallback? onTap;
  final Color? color;

  const SettingsRow({
    super.key,
    this.leading,
    required this.title,
    this.notes = const [],
    this.trailing,
    this.below = const [],
    this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final styles = AppTextStyle(context);

    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 40),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 6,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (leading case final leading?) ...[
                  leading,
                  const SizedBox(width: AppSpacing.md),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: styles.body?.copyWith(color: color)),
                      for (final note in notes) ...[
                        const SizedBox(height: AppSpacing.xxs),
                        Text(note, style: styles.caption),
                      ],
                    ],
                  ),
                ),
                if (trailing case final trailing?) ...[
                  const SizedBox(width: AppSpacing.md),
                  trailing,
                ],
              ],
            ),
            ...below,
          ],
        ),
      ),
    );
    // KA3: a row that opens something is a button, read as its text.
    return onTap == null
        ? content
        : Semantics(
            button: true,
            container: true,
            child: InkWell(onTap: onTap, child: content),
          );
  }
}

/// The colored square with a symbol that starts a row.
class SettingsIcon extends StatelessWidget {
  final IconData icon;
  final Color color;

  const SettingsIcon(this.icon, this.color, {super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(icon, size: 16, color: Colors.white),
    ),
  );
}

/// A pop-up button: the chosen value and what opens the others. A null value
/// is a choice as any other, which Flutter's own popup menu takes for none.
class SettingsPopup<T> extends StatelessWidget {
  final T value;
  final List<(T, String)> items;

  /// Null disables it.
  final ValueChanged<T>? onChanged;

  /// What it chooses, for who cannot see the row.
  final String label;
  final double maxWidth;

  const SettingsPopup({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.label,
    this.maxWidth = 180,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final styles = AppTextStyle(context);
    final change = onChanged;
    final shown = items
        .where((item) => item.$1 == value)
        .map((item) => item.$2)
        .firstOrNull;

    return MenuAnchor(
      menuChildren: [
        for (final (item, text) in items)
          MenuItemButton(
            leadingIcon: Icon(
              item == value ? Icons.check_rounded : null,
              size: 16,
            ),
            onPressed: change == null ? null : () => change(item),
            // KA2: Flutter's menu item has no button flag, so macOS shows it
            // as static text, and VoiceOver cannot press it.
            child: Semantics(
              button: true,
              selected: item == value,
              child: Text(text),
            ),
          ),
      ],
      builder: (context, menu, _) => Semantics(
        button: true,
        enabled: change != null,
        label: label,
        value: shown,
        excludeSemantics: true,
        onTap: change == null ? null : menu.open,
        child: Tooltip(
          message: label,
          child: Material(
            color: colors.onSurface.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: change == null
                  ? null
                  : () => menu.isOpen ? menu.close() : menu.open(),
              child: Container(
                height: 28,
                padding: const EdgeInsets.only(left: 12, right: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxWidth),
                      child: Text(
                        shown ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: styles.body?.copyWith(
                          color: change == null
                              ? colors.onSurfaceVariant
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Icon(
                      Icons.unfold_more_rounded,
                      size: 16,
                      color: colors.onSurfaceVariant,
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

/// A switch of the size macOS has in a settings row.
class SettingsSwitch extends StatelessWidget {
  final bool value;

  /// Null disables it.
  final ValueChanged<bool>? onChanged;

  const SettingsSwitch({super.key, required this.value, this.onChanged});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 38,
    height: 22,
    child: FittedBox(
      child: Switch(
        value: value,
        onChanged: onChanged,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        thumbIcon: const WidgetStatePropertyAll(Icon(null)),
      ),
    ),
  );
}
