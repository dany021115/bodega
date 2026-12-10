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

/// The name of the copy of [current], or null if it was cancelled. [taken]
/// are the bottles there already.
Future<String?> showDuplicateBottleDialog(
  BuildContext context,
  String current, {
  List<String> taken = const [],
}) => showDialog<String>(
  context: context,
  builder: (_) =>
      RenameBottleDialog(current: current, duplicate: true, taken: taken),
);

/// Asks a bottle's name: the new one of [current], or, with [duplicate], the
/// name of its copy.
class RenameBottleDialog extends StatefulWidget {
  final String current;
  final bool duplicate;

  /// The bottles that exist, for a copy to take none of their names.
  final List<String> taken;

  const RenameBottleDialog({
    super.key,
    required this.current,
    this.duplicate = false,
    this.taken = const [],
  });

  @override
  State<RenameBottleDialog> createState() => _RenameBottleDialogState();
}

class _RenameBottleDialogState extends State<RenameBottleDialog> {
  bool _isTaken(String name) =>
      widget.taken.any((other) => other.toLowerCase() == name.toLowerCase());

  /// What the field starts with: the name itself, or for a copy the first
  /// `-copy`, `-copy2`, … that is free (64 letters at most, as R8 says).
  late final _initial = widget.duplicate ? _freeCopyName() : widget.current;

  String _freeCopyName() {
    for (var n = 1; ; n++) {
      final suffix = n == 1 ? '-copy' : '-copy$n';
      final base = widget.current.length > 64 - suffix.length
          ? widget.current.substring(0, 64 - suffix.length)
          : widget.current;
      if (!_isTaken('$base$suffix')) return '$base$suffix';
    }
  }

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
    final taken = widget.duplicate && _isTaken(name);
    final canSave = valid && changed && !taken;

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
            error: name.isEmpty
                ? null
                : !valid
                ? l10n.bottleNameRule
                : taken
                ? l10n.newBottleNameTaken
                : null,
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
