import 'package:bodega/app/bloc/switch/switch_bloc.dart';
import 'package:bodega/app/presentation/switch/widgets/switch_setup_steps.dart';
import 'package:bodega/device/theme/color.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/domain/entities/switch_game.dart';
import 'package:bodega/domain/entities/switch_status.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// What a Switch game file needs to open, as Bodega finds it (switch-support
/// design §9): the setup steps (switch-setup SS9), the quarantine notes, and
/// the emulator's settings. A native game needs no step, but one in
/// quarantine gets the note the emulator gets.
class SwitchStatusPanel extends StatelessWidget {
  /// Null until a read of it succeeds: then the panel offers only Check
  /// again, and the notes of [quarantined].
  final SwitchStatus? status;

  /// The titles of the listed native games that macOS keeps in quarantine.
  final List<String> quarantined;

  /// A folder Bodega found that holds a `prod.keys` (switch-setup SS6).
  final String? keysFolder;

  /// The listed games.
  final List<SwitchGame> games;

  /// Whether an add runs, which disables Add games.
  final bool adding;

  const SwitchStatusPanel({
    super.key,
    required this.status,
    this.quarantined = const [],
    this.keysFolder,
    this.games = const [],
    this.adding = false,
  });

  /// What to do if the app called [name] is kept from starting.
  Widget _note(BuildContext context, String name) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ExcludeSemantics(
          child: Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: AppColor.statusFlaky,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            context.l10n.switchQuarantineNote(name),
            style: AppTextStyle(context).bodySecondary,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bloc = context.read<SwitchBloc>();
    final status = this.status;
    final setUp = status != null && SwitchSetupSteps.isSetUp(status);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (status != null) ...[
          SwitchSetupSteps(
            status: status,
            keysFolder: keysFolder,
            hasGames: games.isNotEmpty,
            extensions: adding ? null : status.extensions,
          ),
          if (status.install?.quarantined ?? false)
            _note(context, status.emulator),
        ],
        for (final title in quarantined) _note(context, title),
        if (status != null && !setUp && games.any((game) => game.native))
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              l10n.switchNativeNoSteps,
              style: AppTextStyle(context).bodySecondary,
            ),
          ),
        // The steps tick by themselves (switch-setup SS7); a look by hand
        // stays, out of the way, while something is missing.
        if (!setUp)
          TextButton.icon(
            onPressed: () => bloc.add(const SwitchEvent.load()),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(l10n.commonCheckAgain),
          ),
        if (status != null) ...[
          const SizedBox(height: AppSpacing.md),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              l10n.switchFullScreen,
              style: AppTextStyle(context).body,
            ),
            value: status.fullscreen,
            onChanged: (value) => bloc.add(SwitchEvent.setFullscreen(value)),
          ),
          // EA3: games open without the emulator's own window.
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.switchHeadless, style: AppTextStyle(context).body),
            subtitle: Text(
              l10n.switchHeadlessNote,
              style: AppTextStyle(context).caption,
            ),
            value: status.headless,
            onChanged: (value) => bloc.add(SwitchEvent.setHeadless(value)),
          ),
        ],
      ],
    );
  }
}
