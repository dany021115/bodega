import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:flutter/material.dart';

/// A search field as macOS has them: a capsule of 28 px with the glass at the
/// left, and a button that empties it once it holds something (AD4).
///
/// The capsule is its own box: a text field's fill is only as tall as its text.
class AppSearchField extends StatefulWidget {
  final String hint;
  final String initial;
  final ValueChanged<String> onChanged;

  /// Enter in the field, for a search too slow to run on every key (BF8).
  final ValueChanged<String>? onSubmitted;

  const AppSearchField({
    super.key,
    required this.hint,
    this.initial = '',
    required this.onChanged,
    this.onSubmitted,
  });

  @override
  State<AppSearchField> createState() => _AppSearchFieldState();
}

class _AppSearchFieldState extends State<AppSearchField> {
  late final _text = TextEditingController(text: widget.initial);
  late final _focus = FocusNode()..addListener(() => setState(() {}));

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _change(String query) {
    setState(() {});
    widget.onChanged(query);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final styles = AppTextStyle(context);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _focus.requestFocus,
      // Only the mouse's way into the field; to assistive tech the field and
      // its clear button are the controls (KA2).
      excludeFromSemantics: true,
      child: Container(
        height: 28,
        padding: const EdgeInsets.only(left: 9, right: 4),
        decoration: BoxDecoration(
          color: colors.onSurface.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
        ),
        // Over the fill, so that the capsule does not grow with the focus.
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _focus.hasFocus
                ? colors.primary
                : colors.onSurface.withValues(alpha: 0.06),
            width: _focus.hasFocus ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Icon(
                Icons.search_rounded,
                size: 16,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: TextField(
                controller: _text,
                focusNode: _focus,
                style: styles.body,
                cursorWidth: 1.5,
                cursorHeight: 15,
                onChanged: _change,
                onSubmitted: widget.onSubmitted,
                decoration: InputDecoration(
                  filled: false,
                  isCollapsed: true,
                  contentPadding: EdgeInsets.zero,
                  hintText: widget.hint,
                  hintStyle: styles.bodySecondary,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
            if (_text.text.isNotEmpty)
              IconButton(
                tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 20,
                  height: 20,
                ),
                iconSize: 14,
                // KA2: the tooltip is not the name on macOS.
                icon: Icon(
                  Icons.cancel_rounded,
                  color: colors.onSurfaceVariant,
                  semanticLabel: MaterialLocalizations.of(context)
                      .deleteButtonTooltip,
                ),
                onPressed: () {
                  _text.clear();
                  _change('');
                },
              )
            else
              const SizedBox(width: AppSpacing.xs),
          ],
        ),
      ),
    );
  }
}
