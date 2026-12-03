import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// KA7: Home and End go to the start and the end of the page. Flutter maps
/// Page Up and Page Down by itself, and not these two. The page is the list
/// with focus inside it or, with nothing focused, the route's primary one: each
/// page marks its main list `primary`. A focused text field keeps its keys.
class PageKeys extends StatelessWidget {
  final Widget child;

  const PageKeys({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Shortcuts(
    shortcuts: const {
      SingleActivator(LogicalKeyboardKey.home): _PageEdgeIntent(end: false),
      SingleActivator(LogicalKeyboardKey.end): _PageEdgeIntent(end: true),
    },
    child: Actions(actions: {_PageEdgeIntent: _PageEdgeAction()}, child: child),
  );
}

class _PageEdgeIntent extends Intent {
  final bool end;

  const _PageEdgeIntent({required this.end});
}

class _PageEdgeAction extends ContextAction<_PageEdgeIntent> {
  /// The list the key scrolls, or null: a text field has focus, or there is
  /// no list.
  ScrollPosition? _position(BuildContext? context) {
    if (context == null ||
        context.findAncestorStateOfType<EditableTextState>() != null) {
      return null;
    }
    if (Scrollable.maybeOf(context)?.position case final position?) {
      return position;
    }
    final primary = PrimaryScrollController.maybeOf(context);
    return primary != null && primary.positions.length == 1
        ? primary.position
        : null;
  }

  @override
  bool isEnabled(_PageEdgeIntent intent, [BuildContext? context]) =>
      _position(context) != null;

  @override
  void invoke(_PageEdgeIntent intent, [BuildContext? context]) {
    final position = _position(context);
    if (position == null) return;
    position.animateTo(
      intent.end ? position.maxScrollExtent : position.minScrollExtent,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
    );
  }
}
