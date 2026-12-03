import 'package:bodega/app/bloc/run_options/run_options_bloc.dart';
import 'package:bodega/app/shared/widgets/discard_guard.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// Edits the bottle's own variables as `NAME=value` lines (EA1). Null when
/// the user cancels; the text is checked by the bloc.
Future<String?> showBottleEnvDialog(
  BuildContext context,
  Map<String, String> env,
) => showDialog<String>(
  context: context,
  builder: (_) => BottleEnvDialog(env: env),
);

class BottleEnvDialog extends StatefulWidget {
  final Map<String, String> env;

  const BottleEnvDialog({super.key, required this.env});

  @override
  State<BottleEnvDialog> createState() => _BottleEnvDialogState();
}

class _BottleEnvDialogState extends State<BottleEnvDialog> {
  late final _text = TextEditingController(text: joinEnv(widget.env));

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);

    return DiscardGuard(
      dirty: _text.text != joinEnv(widget.env),
      child: AlertDialog(
        title: Text(l10n.bottleEnvDialogTitle),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.bottleEnvExplain, style: styles.bodySecondary),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  key: const ValueKey('bottle env'),
                  controller: _text,
                  minLines: 4,
                  maxLines: 10,
                  style: styles.mono,
                  decoration: InputDecoration(
                    hintText: l10n.runOptionsEnvHint,
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_text.text),
            child: Text(l10n.bottleEnvSave),
          ),
        ],
      ),
    );
  }
}
