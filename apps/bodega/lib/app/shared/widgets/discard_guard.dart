import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// KA10: around a dialog with typed text. While it is [dirty], Escape or a
/// click outside asks before dropping the edits. The dialog's own buttons call
/// `Navigator.pop`, which does not ask: Cancel is the user's choice already.
class DiscardGuard extends StatelessWidget {
  final bool dirty;
  final Widget child;

  const DiscardGuard({super.key, required this.dirty, required this.child});

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !dirty,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      if (await confirmDiscard(context) && context.mounted) {
        Navigator.of(context).pop();
      }
    },
    child: child,
  );
}

/// Whether the user drops what they typed. Escape keeps editing.
Future<bool> confirmDiscard(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) {
        final l10n = context.l10n;
        return AlertDialog(
          title: Text(l10n.discardTitle),
          content: Text(l10n.discardBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.discardConfirm),
            ),
            FilledButton(
              autofocus: true,
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.discardKeep),
            ),
          ],
        );
      },
    ) ??
    false;
