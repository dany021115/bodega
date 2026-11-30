import 'package:flutter/material.dart';

/// [child] with a [panel] at its right, whose edge can be dragged; a double
/// click on the edge goes back to the default (AD13).
class ResizablePanel extends StatefulWidget {
  /// What neither side gets narrower than, where there is room for both.
  static const double minPanel = 300, minChild = 340;

  /// How wide the edge is to the pointer.
  static const double grip = 8;

  final Widget child;
  final Widget panel;

  /// The part of the width the panel takes.
  final double part;

  /// Called once a drag ends, or with null for the default.
  final ValueChanged<double?> onChanged;

  const ResizablePanel({
    super.key,
    required this.child,
    required this.panel,
    required this.part,
    required this.onChanged,
  });

  @override
  State<ResizablePanel> createState() => _ResizablePanelState();
}

class _ResizablePanelState extends State<ResizablePanel> {
  /// While it is dragged; the owner hears of it at the end.
  double? _dragged;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final total = constraints.maxWidth;
      final most = total - ResizablePanel.minChild;
      double fit(double width) => most <= ResizablePanel.minPanel
          ? ResizablePanel.minPanel
          : width.clamp(ResizablePanel.minPanel, most);
      final width = fit(_dragged ?? total * widget.part);

      return Stack(
        children: [
          Positioned.fill(right: width, child: widget.child),
          Positioned(
            top: 0,
            bottom: 0,
            right: 0,
            width: width,
            child: widget.panel,
          ),
          Positioned(
            top: 0,
            bottom: 0,
            right: width - ResizablePanel.grip / 2,
            width: ResizablePanel.grip,
            child: MouseRegion(
              cursor: SystemMouseCursors.resizeColumn,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onDoubleTap: () => widget.onChanged(null),
                onHorizontalDragUpdate: (drag) => setState(
                  () => _dragged = fit((_dragged ?? width) - drag.delta.dx),
                ),
                onHorizontalDragEnd: (_) {
                  final dragged = _dragged;
                  if (dragged != null) widget.onChanged(dragged / total);
                  setState(() => _dragged = null);
                },
                onHorizontalDragCancel: () => setState(() => _dragged = null),
              ),
            ),
          ),
        ],
      );
    },
  );
}
