import 'package:bodega/app/bloc/sections/sections_bloc.dart';
import 'package:bodega/app/shared/widgets/settings_group.dart';
import 'package:bodega/device/theme/radius.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// A section of a bottle's column, that stays folded once folded.
class CollapsibleSection extends StatelessWidget {
  final String id;
  final String title;

  /// What VoiceOver reads instead of [title], when the title alone is the
  /// name of another control too (KA4).
  final String? semanticLabel;
  final List<Widget> children;

  /// Whether its children go in one [SettingsGroup] of the section's own.
  final bool grouped;

  /// Whether it starts folded (PW5): then the toggle the sections keep for
  /// [id] opens it, instead of folding it.
  final bool folded;

  const CollapsibleSection({
    super.key,
    required this.id,
    required this.title,
    this.semanticLabel,
    required this.children,
    this.grouped = false,
    this.folded = false,
  });

  @override
  Widget build(BuildContext context) {
    final styles = AppTextStyle(context);
    final colors = Theme.of(context).colorScheme;
    final expanded =
        folded ==
        context.select(
          (SectionsBloc bloc) => bloc.state.collapsed.contains(id),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: expanded,
          child: InkWell(
            borderRadius: AppRadius.xsBorder,
            onTap: () =>
                context.read<SectionsBloc>().add(SectionsEvent.toggle(id)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      expanded
                          ? Icons.expand_more_rounded
                          : Icons.chevron_right_rounded,
                      size: 18,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      title,
                      semanticsLabel: semanticLabel,
                      style: styles.label,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (expanded) ...[
          if (grouped)
            SettingsGroup(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                ),
              ],
            )
          else
            ...children,
          const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }
}
