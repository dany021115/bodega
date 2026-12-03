import 'package:bodega/app/bloc/switch/switch_bloc.dart';
import 'package:bodega/app/presentation/switch/widgets/add_games_button.dart';
import 'package:bodega/app/presentation/switch/widgets/install_firmware_button.dart';
import 'package:bodega/app/presentation/switch/widgets/switch_file_types.dart';
import 'package:bodega/device/theme/color.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/domain/entities/switch_status.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

enum _State { done, current, waiting }

/// "Set up Switch" (switch-setup SS9): the emulator, its keys, its firmware
/// and the games, in that order. Each step is done, current (the first one
/// not done) or waiting, and only the current one shows its actions and its
/// help. Once all four are done, one "Ready" line takes the list's place.
/// Bodega never downloads any of them: the emulator's step opens its official
/// page, and the keys and the firmware come from the user's own picks.
class SwitchSetupSteps extends StatelessWidget {
  /// Where the picker for the emulator's app opens.
  static const applications = '/Applications';

  final SwitchStatus status;

  /// A folder Bodega found that holds a `prod.keys`, while the keys are
  /// missing.
  final String? keysFolder;

  /// Whether the list holds a game.
  final bool hasGames;

  /// Add games' extensions: null while an add runs, which disables it.
  final List<String>? extensions;

  const SwitchSetupSteps({
    super.key,
    required this.status,
    this.keysFolder,
    this.hasGames = false,
    this.extensions,
  });

  /// Whether the emulator, its keys and its firmware are all found: what a
  /// Switch game file needs.
  static bool isSetUp(SwitchStatus status) =>
      status.install != null && status.keys && status.firmware;

  Future<void> _chooseEmulator(BuildContext context) async {
    final bloc = context.read<SwitchBloc>();
    final app = await openFile(
      acceptedTypeGroups: [emulatorAppTypes()],
      initialDirectory: applications,
    );
    if (app != null) bloc.add(SwitchEvent.chooseEmulator(app.path));
  }

  Future<void> _addKeys(BuildContext context) async {
    final bloc = context.read<SwitchBloc>();
    final files = await openFiles(acceptedTypeGroups: [keysFileTypes()]);
    if (files.isNotEmpty) {
      bloc.add(SwitchEvent.installKeys([for (final file in files) file.path]));
    }
  }

  /// The secondary line of a step.
  Widget _line(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xs),
    child: Text(text, style: AppTextStyle(context).bodySecondary),
  );

  /// The step's buttons, under its lines.
  Widget _actions(List<Widget> buttons) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.sm),
    child: Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: buttons,
    ),
  );

  Widget _choose(BuildContext context) => OutlinedButton.icon(
    onPressed: () => _chooseEmulator(context),
    icon: const Icon(Icons.folder_open_rounded, size: 18),
    label: Text(context.l10n.switchChooseEmulator(status.emulator)),
  );

  /// What the emulator's step says once it is found: where, and, while the
  /// copy in use is the pick, Choose again, as a copy in Applications always
  /// comes first (switch-support design §2).
  List<Widget> _emulatorFound(BuildContext context, EmulatorInstall install) {
    final l10n = context.l10n;
    return [
      _line(context, switch (install) {
        EmulatorInstall(:final app, version: null) =>
          l10n.switchEmulatorFoundNoVersion(status.emulator, app),
        EmulatorInstall(:final app, :final version?) =>
          l10n.switchEmulatorFound(status.emulator, version, app),
      }),
      if (install.picked) _actions([_choose(context)]),
    ];
  }

  Widget _step(
    BuildContext context, {
    required int number,
    required String title,
    required _State state,
    List<Widget> done = const [],
    List<Widget> current = const [],
  }) {
    final style = AppTextStyle(context);
    final secondary = style.bodySecondary?.color;
    final accent = Theme.of(context).colorScheme.primary;
    final mark = state == _State.done
        ? const Icon(
            Icons.check_circle_rounded,
            size: 22,
            color: AppColor.statusTested,
          )
        : Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: (state == _State.current ? accent : secondary) ?? accent,
                width: 1.5,
              ),
            ),
            child: Text(
              '$number',
              style: style.caption?.copyWith(
                color: state == _State.current ? accent : secondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          );

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(child: mark),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  label: context.l10n.switchStepState(title, state.name),
                  excludeSemantics: true,
                  child: Text(
                    title,
                    style: state == _State.waiting
                        ? style.bodySecondary
                        : style.body,
                  ),
                ),
                if (state == _State.done) ...done,
                if (state == _State.current) ...current,
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = status.emulator;
    final install = status.install;

    if (isSetUp(status) && hasGames) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ExcludeSemantics(
              child: Icon(
                Icons.check_circle_rounded,
                size: 22,
                color: AppColor.statusTested,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.switchReady(name),
                    style: AppTextStyle(context).body,
                  ),
                  ..._emulatorFound(context, install!),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final found = [install != null, status.keys, status.firmware, hasGames];
    final first = found.indexOf(false);
    _State state(int index) => found[index]
        ? _State.done
        : index == first
        ? _State.current
        : _State.waiting;
    final keysFolder = this.keysFolder;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Semantics(
            header: true,
            child: Text(
              l10n.switchSetupTitle,
              style: AppTextStyle(context).subsectionTitle,
            ),
          ),
        ),
        _step(
          context,
          number: 1,
          title: l10n.switchStepEmulator(name),
          state: state(0),
          done: [if (install != null) ..._emulatorFound(context, install)],
          current: [
            _line(context, l10n.switchEmulatorMissing(name)),
            _actions([
              FilledButton.icon(
                onPressed: () => launchUrl(Uri.parse(status.page)),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: Text(l10n.switchDownloadEmulator(name)),
              ),
              _choose(context),
            ]),
            _line(context, l10n.switchAfterDownload(status.appName)),
          ],
        ),
        _step(
          context,
          number: 2,
          title: l10n.switchStepKeys,
          state: state(1),
          done: [_line(context, l10n.switchKeys(name, 'found'))],
          current: [
            if (keysFolder != null) ...[
              _line(context, l10n.switchKeysFound(keysFolder)),
              _actions([
                FilledButton.icon(
                  onPressed: () => context.read<SwitchBloc>().add(
                    SwitchEvent.installKeys([keysFolder]),
                  ),
                  icon: const Icon(Icons.key_rounded, size: 18),
                  label: Text(l10n.switchUseFoundKeys),
                ),
                OutlinedButton(
                  onPressed: () => _addKeys(context),
                  child: Text(l10n.switchAddKeys),
                ),
              ]),
            ] else ...[
              _actions([
                FilledButton.icon(
                  onPressed: () => _addKeys(context),
                  icon: const Icon(Icons.key_rounded, size: 18),
                  label: Text(l10n.switchAddKeys),
                ),
              ]),
              _line(context, l10n.switchKeysHelp(name)),
            ],
          ],
        ),
        _step(
          context,
          number: 3,
          title: l10n.switchStepFirmware,
          state: state(2),
          done: [_line(context, l10n.switchFirmware(name, 'found'))],
          current: [
            _actions([const InstallFirmwareButton()]),
            _line(context, l10n.switchFirmwareHelp(name)),
          ],
        ),
        _step(
          context,
          number: 4,
          title: l10n.switchStepGames,
          state: state(3),
          current: [
            _actions([AddGamesButton(extensions: extensions)]),
            _line(context, l10n.switchGamesHelp),
          ],
        ),
      ],
    );
  }
}
