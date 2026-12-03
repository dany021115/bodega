import 'package:flutter/material.dart';

/// KA2, KA3: one button node for a tappable that is not an `IconButton`, named
/// [label] once, with the tap and [selected]. On macOS a node is named by its
/// label, never by its tooltip, so the tooltip here only repeats [label] for
/// the mouse and adds no second name; [child]'s own text and icons are left
/// out of the tree, which is what stops a name being read twice.
class TapTarget extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool? selected;

  /// False where [child] already shows [label] as text.
  final bool tooltip;
  final Widget child;

  const TapTarget({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
    this.selected,
    this.tooltip = true,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: onTap != null,
    selected: selected,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: tooltip
        ? Tooltip(message: label, excludeFromSemantics: true, child: child)
        : child,
  );
}
