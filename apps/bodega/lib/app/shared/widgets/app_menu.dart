import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';

enum AppMenuAction {
  open,
  edit,
  options,
  ports,
  hud,
  native,
  rosetta,
  library,
  hide,
}

/// The widest a popup menu gets.
const double _menuWidth = 280;

/// Where a card's menu opens: beside [anchor], the widget of its menu button,
/// at its right, or at its left when there is no room (so it always shows in
/// the same place for the same button).
RelativeRect menuBeside(BuildContext anchor) {
  final button = anchor.findRenderObject()! as RenderBox;
  final overlay = Overlay.of(anchor).context.findRenderObject()! as RenderBox;
  final rect =
      button.localToGlobal(Offset.zero, ancestor: overlay) & button.size;
  final width = overlay.size.width;
  final toRight = width - rect.right >= _menuWidth || rect.left < _menuWidth;

  // The popup grows from `left` when it is smaller than `right`, and from the
  // right edge otherwise.
  return toRight
      ? RelativeRect.fromLTRB(rect.right, rect.top, width, 0)
      : RelativeRect.fromLTRB(width, rect.top, width - rect.left, 0);
}

/// The menu every app card and row shares, beside [anchor] ([menuBeside]).
Future<AppMenuAction?> showAppMenu(
  BuildContext anchor, {
  required bool inLibrary,
  required bool hud,

  /// The app's bottle runs on the Native engine: its options get an item.
  bool native = false,

  /// It can also open on the Rosetta engine (ER6): a Native app whose exe
  /// is outside its bottle.
  bool rosetta = false,

  /// It runs now, so its ports can be shown (AP8).
  bool running = false,
}) {
  final l10n = anchor.l10n;

  return showMenu<AppMenuAction>(
    context: anchor,
    position: menuBeside(anchor),
    items: [
      PopupMenuItem(value: AppMenuAction.open, child: Text(l10n.commonOpen)),
      PopupMenuItem(value: AppMenuAction.edit, child: Text(l10n.appMenuEdit)),
      PopupMenuItem(
        value: AppMenuAction.options,
        child: Text(l10n.bottleRunWithOptions),
      ),
      PopupMenuItem(
        value: AppMenuAction.ports,
        enabled: running,
        child: Text(l10n.portsMenu),
      ),
      // A switch that is saved for this app: the item's tap flips it.
      PopupMenuItem(
        value: AppMenuAction.hud,
        child: Row(
          children: [
            Expanded(child: Text(l10n.appMenuHud)),
            IgnorePointer(
              child: Switch(value: hud, onChanged: (_) {}),
            ),
          ],
        ),
      ),
      if (native)
        PopupMenuItem(
          value: AppMenuAction.native,
          child: Text(l10n.appMenuNativeOptions),
        ),
      if (rosetta)
        PopupMenuItem(
          value: AppMenuAction.rosetta,
          child: Text(l10n.appMenuOpenRosetta),
        ),
      PopupMenuItem(
        value: AppMenuAction.library,
        child: Text(inLibrary ? l10n.libraryRemove : l10n.libraryAdd),
      ),
      PopupMenuItem(value: AppMenuAction.hide, child: Text(l10n.appMenuHide)),
    ],
  );
}
