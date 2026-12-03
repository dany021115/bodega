import 'package:flutter/material.dart';

/// KA6: a 2 px ring around [child] while a control inside it has keyboard
/// focus. For filled controls, where the theme's focus layer has the fill's
/// own colour and cannot show. A mouse click leaves no ring.
class FocusRing extends StatefulWidget {
  final Widget child;
  final BorderRadius? borderRadius;
  final BoxShape shape;

  const FocusRing({
    super.key,
    required this.child,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
  });

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  bool _focused = false;

  // A click keeps the focus but changes the mode: the ring follows the mode.
  void _modeChanged(FocusHighlightMode _) => setState(() {});

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_modeChanged);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_modeChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final keyboard =
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) => setState(() => _focused = focused),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          shape: widget.shape,
          borderRadius: widget.shape == BoxShape.circle
              ? null
              : widget.borderRadius,
          border: _focused && keyboard
              ? Border.all(
                  color: Theme.of(context).colorScheme.onSurface,
                  width: 2,
                )
              : null,
        ),
        child: widget.child,
      ),
    );
  }
}
