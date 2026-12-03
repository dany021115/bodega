import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A bottle's name, which is also its folder name (R8). As it is typed, a
/// space becomes `-` and Spanish letters lose their marks, so "Mis juegos" is
/// accepted as "Mis-juegos" (F-05). [error] shows whole under the field, as a
/// text of its own: macOS does not publish what is inside a text field.
class BottleNameField extends StatelessWidget {
  final TextEditingController? controller;
  final String? error;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;

  const BottleNameField({
    super.key,
    this.controller,
    required this.error,
    required this.onChanged,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: controller,
          autofocus: true,
          inputFormatters: const [BottleNameFormatter()],
          decoration: InputDecoration(
            labelText: context.l10n.commonName,
            // The field turns red; the words go below it.
            error: error == null ? null : const SizedBox.shrink(),
          ),
          onChanged: onChanged,
          onSubmitted: onSubmitted,
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: AppTextStyle(context).caption
                    ?.copyWith(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
      ],
    );
  }
}

/// A space to `-`, and á é í ó ú ü ñ to their plain letters. Each is one
/// character for one, so the cursor stays where it was.
class BottleNameFormatter extends TextInputFormatter {
  const BottleNameFormatter();

  static const _plain = {
    ' ': '-',
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
    'ñ': 'n',
    'Á': 'A',
    'É': 'E',
    'Í': 'I',
    'Ó': 'O',
    'Ú': 'U',
    'Ü': 'U',
    'Ñ': 'N',
  };

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // An accent being composed (a dead key) is left alone until it is done.
    if (newValue.composing.isValid && !newValue.composing.isCollapsed) {
      return newValue;
    }
    final text = newValue.text.split('').map((c) => _plain[c] ?? c).join();
    return text == newValue.text ? newValue : newValue.copyWith(text: text);
  }
}
