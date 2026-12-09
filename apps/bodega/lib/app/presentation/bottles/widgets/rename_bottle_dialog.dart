import 'package:bodega/app/shared/widgets/bottle_name_field.dart';
import 'package:bodega/app/shared/widgets/discard_guard.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// The bottle's name is also its folder name.
final RegExp _validName = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]{0,63}$');

/// The new name, or null if it was cancelled.
Future<String?> showRenameBottleDialog(BuildContext context, String current) =>
    showDialog<String>(
      context: context,
      builder: (_) => RenameBottleDialog(current: current),
    );

/// The name of the copy of [current], or null if it was cancelled.
Future<String?> showDuplicateBottleDialog(
  BuildContext context,
  String current,
) => showDialog<String>(
  context: context,
  builder: (_) => RenameBottleDialog(current: current, duplicate: true),
);

/// Asks a bottle's name: the new one of [current], or, with [duplicate], the
/// name of its copy.
class RenameBottleDialog extends StatefulWidget {
  final String current;
  final bool duplicate;

  const RenameBottleDialog({
    super.key,
    required this.current,
    this.duplicate = false,
  });

  @override
  State<RenameBottleDialog> createState() => _RenameBottleDialogState();
}

class _RenameBottleDialogState extends State<RenameBottleDialog> {
  /// What the field starts with: the name itself, or for a copy a name that
  /// is free to take (64 letters at most, as R8 says).
  late final _initial = widget.duplicate
      ? '${widget.current.substring(0, widget.current.length.clamp(0, 59))}-copy'
      : widget.current;
  late final _name = TextEditingController(text: _initial);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = _name.text.trim();
    final valid = _validName.hasMatch(name);
    final changed = name != widget.current;
    final canSave = valid && changed;

    return DiscardGuard(
      dirty: _name.text != _initial,
      child: AlertDialog(
        title: Text(
          widget.duplicate ? l10n.duplicateBottleTitle : l10n.renameBottleTitle,
        ),
        content: SizedBox(
          width: 360,
          child: BottleNameField(
            controller: _name,
            error: name.isEmpty || valid ? null : l10n.bottleNameRule,
            onChanged: (_) => setState(() {}),
            onSubmitted: canSave
                ? (_) => Navigator.of(context).pop(name)
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: canSave ? () => Navigator.of(context).pop(name) : null,
            child: Text(
              widget.duplicate ? l10n.commonDuplicate : l10n.commonRename,
            ),
          ),
        ],
      ),
    );
  }
}
