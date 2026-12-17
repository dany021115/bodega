import 'package:bodega/app/bloc/lan/lan_bloc.dart';
import 'package:bodega/app/bloc/bottle_detail/bottle_detail_bloc.dart';
import 'package:bodega/app/bloc/bottles/bottles_bloc.dart';
import 'package:bodega/app/bloc/dependencies/dependencies_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/bloc/setup/setup_bloc.dart';
import 'package:bodega/app/presentation/add_app/add_app_dialog.dart';
import 'package:bodega/app/presentation/bottle_files/bottle_files_dialog.dart';
import 'package:bodega/app/presentation/bottles/widgets/bottle_env_dialog.dart';
import 'package:bodega/app/presentation/bottles/widgets/dependencies_section.dart';
import 'package:bodega/app/presentation/bottles/widgets/games_section.dart';
import 'package:bodega/app/presentation/bottles/widgets/gamepads_section.dart';
import 'package:bodega/app/presentation/bottles/widgets/hidden_apps_dialog.dart';
import 'package:bodega/app/presentation/bottles/widgets/log_dialog.dart';
import 'package:bodega/app/presentation/bottles/widgets/rename_bottle_dialog.dart';
import 'package:bodega/app/presentation/bottles/widgets/run_options_dialog.dart';
import 'package:bodega/app/presentation/bottles/widgets/windows_user_dialog.dart';
import 'package:bodega/app/shared/graphics_of.dart';
import 'package:bodega/app/shared/text/backend_text.dart';
import 'package:bodega/app/shared/text/hint_text.dart';
import 'package:bodega/app/shared/text/native_text.dart';
import 'package:bodega/app/shared/text/runtime_text.dart';
import 'package:bodega/app/shared/widgets/collapsible_section.dart';
import 'package:bodega/app/shared/widgets/confirm_dialog.dart';
import 'package:bodega/app/shared/widgets/custom_loading.dart';
import 'package:bodega/app/shared/widgets/settings_group.dart';
import 'package:bodega/app/shared/widgets/status_chip.dart';
import 'package:bodega/app/shared/widgets/stop_bottle.dart';
import 'package:bodega/device/theme/color.dart';
import 'package:bodega/device/theme/radius.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/domain/entities/bottle_detail.dart';
import 'package:bodega/domain/entities/native_move_step.dart';
import 'package:bodega/domain/entities/retina_mode.dart';
import 'package:bodega/domain/entities/run_hint.dart';
import 'package:bodega/domain/entities/runtime_kind.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

/// What can be done with a bottle: its panel at the right of the applications,
/// or below them when there is no room.
class BottleColumn extends StatelessWidget {
  final BottleDetail detail;
  final bool isBusy;
  final bool isOpen;
  final List<RunHint> hints;

  /// The bottle being copied, and the one being saved as a file, if there is
  /// one: only one job runs at a time, and an import is one too.
  final String? duplicating;
  final String? exporting;
  final bool importing;

  const BottleColumn({
    super.key,
    required this.detail,
    required this.isBusy,
    required this.isOpen,
    required this.hints,
    this.duplicating,
    this.exporting,
    this.importing = false,
  });

  bool get _working => duplicating != null || exporting != null || importing;

  static const windowsNames = {
    'win11': 'Windows 11',
    'win10': 'Windows 10',
    'win81': 'Windows 8.1',
    'win7': 'Windows 7',
  };

  /// Wine's own tools: each one opens its window.
  static List<(String, String, List<String>)> panels(AppL10n l10n) => [
    (l10n.bottleToolWineConfig, 'winecfg', const <String>[]),
    (l10n.bottleToolRegistry, 'regedit', const <String>[]),
    (l10n.bottleToolTaskManager, 'taskmgr', const <String>[]),
    (l10n.bottleToolControlPanel, 'control', const <String>[]),
    (l10n.bottleToolGameControllers, 'control', const ['joy.cpl']),
    (l10n.bottleToolUninstall, 'uninstaller', const <String>[]),
  ];

  /// [backend] as the user reads it: its name and plain words, or the
  /// Automatic option (PW4).
  static String _backendName(AppL10n l10n, String backend) =>
      backendLabelText(l10n, backend);

  Future<bool> _closes(BuildContext context, String title) => confirm(
    context,
    title: title,
    message: context.l10n.bottleStopConfirm(detail.name),
    action: context.l10n.commonChange,
  );

  Future<void> _changeUser(BuildContext context) async {
    final bloc = context.read<BottleDetailBloc>();
    final user = await showWindowsUserDialog(
      context,
      current: detail.user,
      macUser: detail.macUser,
      problem: bloc.userProblem,
    );
    if (user != null) {
      bloc.add(BottleDetailEvent.setUser(user.isEmpty ? null : user));
    }
  }

  Future<void> _rename(BuildContext context) async {
    final bloc = context.read<BottleDetailBloc>();
    final newName = await showRenameBottleDialog(context, detail.name);
    if (newName != null) bloc.add(BottleDetailEvent.rename(newName));
  }

  /// V14: closing the bottle for the copy is asked first.
  Future<void> _duplicate(BuildContext context) async {
    final l10n = context.l10n;
    final bottles = context.read<BottlesBloc>();
    final copy = await showDuplicateBottleDialog(
      context,
      detail.name,
      taken: [for (final bottle in bottles.state.bottles) bottle.name],
    );
    if (copy == null || !context.mounted) return;
    if (isOpen &&
        !await confirm(
          context,
          title: l10n.duplicateBottleTitle,
          message: l10n.bottleStopConfirm(detail.name),
          action: l10n.commonDuplicate,
        )) {
      return;
    }
    // Asked, the engine closes the bottle; unasked, it refuses an open one,
    // which the list this page reads may not know yet.
    bottles.add(BottlesEvent.duplicate(detail.name, copy, stop: isOpen));
  }

  /// V14: where to save it first, then, if the bottle looks open, closing it.
  Future<void> _export(BuildContext context) async {
    final l10n = context.l10n;
    final bottles = context.read<BottlesBloc>();
    final target = await getSaveLocation(
      suggestedName: '${detail.name}.tar.gz',
      acceptedTypeGroups: [
        XTypeGroup(label: l10n.exportBottleFileType, extensions: const ['gz']),
      ],
    );
    if (target == null || !context.mounted) return;
    if (isOpen &&
        !await confirm(
          context,
          title: l10n.commonExport,
          message: l10n.bottleStopConfirm(detail.name),
          action: l10n.commonExport,
        )) {
      return;
    }
    // A name without the extension would be an archive nothing recognises.
    final file = target.path.endsWith('.gz')
        ? target.path
        : '${target.path}.tar.gz';
    bottles.add(BottlesEvent.export(detail.name, file, stop: isOpen));
  }

  Future<void> _delete(BuildContext context) async {
    final bloc = context.read<BottleDetailBloc>();
    final l10n = context.l10n;
    final confirmed = await confirm(
      context,
      title: l10n.bottleDeleteTitle(detail.name),
      message: l10n.bottleDeleteConfirm,
      action: l10n.commonDelete,
    );
    if (confirmed) bloc.add(const BottleDetailEvent.delete());
  }

  /// F-27: "wineboot · Dec 2, 15:47", not the file's UTC name.
  static String _logTitle(BuildContext context, BottleLogEntry log) {
    final program = log.name
        .replaceFirst(RegExp(r'^\d{4}-\d{2}-\d{2}T[\d.-]+Z-'), '')
        .replaceFirst(RegExp(r'\.log$'), '');
    final when = DateFormat.MMMd(
      Localizations.localeOf(context).toLanguageTag(),
    ).add_Hm().format(log.modified.toLocal());
    return context.l10n.bottleLogTitle(program, when);
  }

  Widget _quick(
    IconData icon,
    String label,
    VoidCallback onPressed, {
    bool enabled = true,
    Color? color,
  }) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(foregroundColor: color),
    onPressed: isBusy || !enabled ? null : onPressed,
    icon: Icon(icon, size: 16),
    // F-10: two lines before an ellipsis, as "Ejecutar con opciones…" needs.
    label: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis),
  );

  Widget _switch(
    BuildContext context,
    String title,
    String note,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    final change = isBusy ? null : onChanged;
    return MergeSemantics(
      child: SettingsRow(
        title: title,
        notes: [note],
        trailing: SettingsSwitch(value: value, onChanged: change),
        onTap: change == null ? null : () => change(!value),
      ),
    );
  }

  Widget _identity(BuildContext context, String label, Color color) {
    final styles = AppTextStyle(context);
    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: AppRadius.smBorder,
              ),
              child: ExcludeSemantics(
                child: Icon(Icons.wine_bar_rounded, color: colors.onPrimary),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          detail.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: styles.sectionTitle,
                        ),
                      ),
                      IconButton(
                        tooltip: isOpen
                            ? context.l10n.bottleRenameStopFirst
                            : context.l10n.commonRename,
                        visualDensity: VisualDensity.compact,
                        // KA2: the tooltip is not the name on macOS.
                        icon: Icon(
                          Icons.edit_rounded,
                          size: 18,
                          semanticLabel: isOpen
                              ? context.l10n.bottleRenameStopFirst
                              : context.l10n.commonRename,
                        ),
                        onPressed: isBusy || isOpen
                            ? null
                            : () => _rename(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  StatusChip(label: label, color: color),
                ],
              ),
            ),
          ],
        ),
        for (final hint in hints) ...[
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.warning_amber_rounded, size: 18, color: colors.error),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  hint.localized(context.l10n),
                  style: styles.bodySecondary,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// A native bottle: Mach9's Wine, without Rosetta's options (MA7).
  bool get _native => detail.runtime == RuntimeKind.mach9;

  Widget _facts(BuildContext context, {required bool engine}) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);
    final colors = Theme.of(context).colorScheme;

    // One line of words instead of boxes, which cut them short.
    Widget fact(String label, String value, {bool named = false}) => Tooltip(
      message: label,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 3,
        ),
        decoration: BoxDecoration(
          color: colors.onSurface.withValues(alpha: 0.07),
          borderRadius: AppRadius.xlBorder,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // PW4: a long plain name wraps in a narrow column.
            Flexible(
              child: Text(
                value,
                style: styles.caption?.copyWith(color: colors.onSurface),
              ),
            ),
            if (named) ...[
              const SizedBox(width: 3),
              Text(label, style: styles.caption),
            ],
          ],
        ),
      ),
    );

    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        fact(
          l10n.bottleFactApps(detail.apps.length),
          '${detail.apps.length}',
          named: true,
        ),
        fact('Windows', windowsNames[detail.windows] ?? detail.windows),
        fact(l10n.bottleGraphics, _backendName(l10n, detail.backend)),
        if (engine)
          // F-09: one text, so each language puts "engine" where it goes.
          fact(l10n.bottleEngine, runtimeChipText(l10n, detail.runtime)),
      ],
    );
  }

  /// PA8, EM3: a Rosetta bottle can move to the installed Native engine, and
  /// a Native one back to Rosetta; while it moves, the step.
  Widget _moveEngine(BuildContext context) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);
    final bloc = context.read<BottleDetailBloc>();
    final step = context.select<BottleDetailBloc, NativeMoveStep?>(
      (bloc) => bloc.state.moveStep,
    );
    final to = _native ? RuntimeKind.bodega : RuntimeKind.mach9;
    if (step != null) {
      return Row(
        children: [
          const CustomLoading(size: 16),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                nativeMoveStepText(l10n, step, to),
                style: styles.body,
              ),
            ),
          ),
        ],
      );
    }
    final rosetta = to == RuntimeKind.bodega;
    // EM3: the apps that need the Native engine won't run after a move back.
    final arm64 = [
      for (final app in detail.apps)
        if (app.arm64) app.title,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          rosetta ? l10n.bottleMoveToRosettaNote : l10n.bottleMoveToNativeNote,
          style: styles.caption,
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton(
          onPressed: isBusy || !detail.ready
              ? null
              : () async {
                  if (await confirm(
                    context,
                    title: rosetta
                        ? l10n.bottleMoveTitleRosetta(detail.name)
                        : l10n.bottleMoveTitle(detail.name),
                    message: [
                      if (rosetta)
                        l10n.bottleMoveMessageRosetta(detail.name)
                      else
                        l10n.bottleMoveMessage(detail.name),
                      if (rosetta && arm64.isNotEmpty)
                        l10n.bottleMoveArm64(arm64.length, arm64.join(', ')),
                    ].join('\n\n'),
                    action: l10n.bottleMoveAction,
                  )) {
                    bloc.add(BottleDetailEvent.moveTo(to));
                  }
                },
          child: Text(
            rosetta ? l10n.bottleMoveToRosetta : l10n.bottleMoveToNative,
          ),
        ),
      ],
    );
  }

  /// MB7: a native bottle without Wine Mono, and the button that installs it.
  Widget _monoWarning(BuildContext context) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: AppRadius.smBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ExcludeSemantics(
                child: Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: AppColor.statusFlaky,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(l10n.bottleMonoMissing, style: styles.caption),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton(
            onPressed: isBusy || !detail.ready
                ? null
                : () => context.read<BottleDetailBloc>().add(
                    const BottleDetailEvent.installMono(),
                  ),
            child: Text(l10n.bottleInstallMono),
          ),
        ],
      ),
    );
  }

  /// G4: the apps that the backend chosen for the bottle does not suit.
  String? _misfits(BuildContext context) {
    final backend = detail.backend;
    if (backend == 'auto') return null;
    final l10n = context.l10n;
    final apps = [
      for (final app in detail.apps)
        if (graphicsOf(context, detail.name, app.exe) case final graphics?
            when graphics.misfits.contains(backend))
          '${app.title} (${graphicsLabelText(l10n, graphics)})',
    ];
    if (apps.isEmpty) return null;
    // The option it points to comes in by its own text, as the dropdown says.
    return l10n.bottleMisfitWarning(
      backend,
      apps.join(', '),
      l10n.bottleGraphicsAuto,
    );
  }

  /// BF9: the bottle's files; a program to add goes on to the add-app
  /// dialog, already chosen, and its needs are offered as there (DA6).
  Future<void> _browseFiles(BuildContext context) async {
    final name = detail.name;
    final file = await showBottleFilesDialog(context, bottle: name);
    if (file == null || !context.mounted) return;
    final key = await showAddAppDialog(
      context,
      bottle: name,
      native: _native,
      exe: file.path,
    );
    if (key != null && context.mounted) {
      context.read<DependenciesBloc>().add(DependenciesEvent.offer(name, key));
    }
  }

  Widget _quickActions(BuildContext context) {
    final l10n = context.l10n;
    final library = context.read<LibraryBloc>();
    final colors = Theme.of(context).colorScheme;
    final name = detail.name;

    final actions = [
      if (isOpen)
        _quick(
          Icons.stop_rounded,
          l10n.commonStop,
          () => confirmStopBottle(context, name),
          color: colors.error,
        ),
      _quick(
        Icons.play_arrow_rounded,
        l10n.bottleRunWithOptions,
        () => showRunOptions(
          context,
          bottle: name,
          backends: detail.installedBackends,
          runtime: detail.runtime,
        ),
        enabled: detail.ready,
      ),
      // Runs a program once: it is not kept in the bottle's list.
      _quick(Icons.file_open_rounded, l10n.bottleRunExe, () async {
        final file = await openFile(
          acceptedTypeGroups: [
            XTypeGroup(
              label: l10n.commonProgramsFileType,
              extensions: const ['exe', 'EXE'],
            ),
          ],
        );
        if (file != null) library.add(LibraryEvent.run(name, file.path));
      }, enabled: detail.ready),
      _quick(
        Icons.folder_open_rounded,
        l10n.bottleDriveC,
        () => launchUrl(Uri.directory(detail.driveC)),
        enabled: detail.ready,
      ),
      _quick(
        Icons.travel_explore_rounded,
        l10n.bottleFilesBrowse,
        () => _browseFiles(context),
        enabled: detail.ready,
      ),
      _quick(
        Icons.terminal_rounded,
        l10n.bottleTerminal,
        () => library.add(LibraryEvent.run(name, 'wineconsole', ['cmd'])),
        enabled: detail.ready,
      ),
    ];

    // Two equal columns, so the buttons line up whatever they say, and as
    // tall as the taller one of their row.
    return Column(
      children: [
        for (var i = 0; i < actions.length; i += 2) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: actions[i]),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: i + 1 < actions.length
                      ? actions[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _duplicateButton(BuildContext context) {
    final copying = duplicating == detail.name;
    return OutlinedButton.icon(
      onPressed: isBusy || _working ? null : () => _duplicate(context),
      icon: copying
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.copy_rounded, size: 18),
      label: Text(
        copying ? context.l10n.bottleDuplicating : context.l10n.commonDuplicate,
      ),
    );
  }

  Widget _exportButton(BuildContext context) {
    final saving = exporting == detail.name;
    return OutlinedButton.icon(
      onPressed: isBusy || _working ? null : () => _export(context),
      icon: saving
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.ios_share_rounded, size: 18),
      label: Text(
        saving ? context.l10n.bottleExporting : context.l10n.commonExport,
      ),
    );
  }

  Widget _deleteButton(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(foregroundColor: colors.error),
      onPressed: isBusy ? null : () => _delete(context),
      icon: const Icon(Icons.delete_outline_rounded, size: 18),
      label: Text(context.l10n.bottleDelete),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);
    final bloc = context.read<BottleDetailBloc>();
    final library = context.read<LibraryBloc>();
    final caps = context.read<SetupBloc>().state.capabilities;
    final colors = Theme.of(context).colorScheme;
    final name = detail.name;
    // The current one too: it may have been uninstalled by hand.
    final backends = {'auto', ...detail.installedBackends, detail.backend};
    final (status, color) = !detail.ready
        ? ('incomplete', AppColor.statusFlaky)
        : isOpen
        ? ('open', AppColor.statusTested)
        : ('closed', AppColor.statusUntested);
    // PW5: the expert settings, in Advanced.
    final advanced = <Widget>[
      // F-20: each only once what it needs is installed.
      if (caps.dlss &&
          (_native
              ? detail.mach9Dlss
              : detail.installedBackends.any(
                  const {'d3dmetal', 'dxmt'}.contains,
                )))
        _switch(
          context,
          'DLSS',
          _native ? l10n.bottleDlssNoteNative : l10n.bottleDlssNote,
          detail.dlss,
          (value) => bloc.add(BottleDetailEvent.setDlss(value)),
        ),
      // LN8: the game's LAN matches reach the room, on either engine.
      if (caps.lanPlay)
        _switch(
          context,
          l10n.bottleLanPlay,
          context.select((LanBloc lan) => lan.state.inRoom)
              ? l10n.bottleLanPlayInRoom
              : l10n.bottleLanPlayNoRoom,
          detail.lanPlay,
          (value) => bloc.add(BottleDetailEvent.setLanPlay(value)),
        ),
      // ER8: D3DMetal's Metal 4, to try against the default.
      if (caps.d3dmetal &&
          !_native &&
          detail.installedBackends.contains('d3dmetal'))
        _switch(
          context,
          l10n.bottleMetal4,
          l10n.bottleMetal4Note,
          detail.metal4,
          (value) => bloc.add(BottleDetailEvent.setMetal4(value)),
        ),
      if (caps.syncModes.length > 1)
        _switch(
          context,
          'msync',
          l10n.bottleChangeCloses,
          detail.sync == 'msync',
          (value) async {
            if (await _closes(
              context,
              value ? l10n.bottleMsyncOn : l10n.bottleMsyncOff,
            )) {
              bloc.add(BottleDetailEvent.setSync(value ? 'msync' : 'none'));
            }
          },
        ),
      if (caps.avx && !_native)
        _switch(
          context,
          l10n.bottleAvx,
          l10n.bottleAvxNote,
          detail.avx,
          (value) => bloc.add(BottleDetailEvent.setAvx(value)),
        ),
      if (caps.dxvkAsync)
        _switch(
          context,
          l10n.bottleDxvkAsync,
          l10n.bottleDxvkAsyncNote,
          detail.dxvkAsync,
          (value) => bloc.add(BottleDetailEvent.setDxvkAsync(value)),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _identity(context, l10n.bottleStatus(status), color),
        const SizedBox(height: AppSpacing.lg),
        // AVX is Rosetta's own option, so a host that offers it runs
        // bottles under Rosetta, and the engine is worth saying there.
        _facts(context, engine: _native || caps.avx),
        if (_native && detail.monoMissing) ...[
          const SizedBox(height: AppSpacing.md),
          _monoWarning(context),
        ],
        const SizedBox(height: AppSpacing.lg),
        _quickActions(context),
        CollapsibleSection(
          id: 'settings',
          title: l10n.bottleSectionSettings,
          children: [
            SettingsGroup(
              title: l10n.bottleGroupDisplay,
              children: [
                SettingsRow(
                  title: l10n.bottleGraphics,
                  notes: [?_misfits(context)],
                  below: [Text(l10n.graphicsExplained, style: styles.caption)],
                  trailing: SettingsPopup<String>(
                    key: ValueKey('backend ${detail.backend}'),
                    label: l10n.bottleGraphics,
                    value: detail.backend,
                    items: [
                      for (final backend in backends)
                        (backend, _backendName(l10n, backend)),
                    ],
                    onChanged: isBusy
                        ? null
                        : (backend) =>
                              bloc.add(BottleDetailEvent.setBackend(backend)),
                  ),
                ),
                // ER7: the Mac's bottles of both engines follow the display.
                if (caps.highRes && (_native || caps.retina))
                  SettingsRow(
                    title: l10n.bottleRetina,
                    below: [Text(l10n.bottleRetinaNote, style: styles.caption)],
                    trailing: SettingsPopup<RetinaMode>(
                      key: ValueKey('retina ${detail.retina.name}'),
                      label: l10n.bottleRetina,
                      value: detail.retina,
                      items: [
                        for (final mode in RetinaMode.values)
                          (mode, retinaModeText(l10n, mode)),
                      ],
                      maxWidth: 120,
                      onChanged: isBusy
                          ? null
                          : (mode) =>
                                bloc.add(BottleDetailEvent.setRetina(mode)),
                    ),
                  )
                else if (caps.highRes)
                  // Linux: on or off, which the next session takes (ER7), so
                  // nothing closes.
                  _switch(
                    context,
                    l10n.bottleHighRes,
                    l10n.bottleHighResNote,
                    detail.highRes,
                    (value) => bloc.add(BottleDetailEvent.setHighRes(value)),
                  ),
                if (caps.gpu)
                  SettingsRow(
                    title: l10n.bottleGpu,
                    trailing: SettingsPopup<String>(
                      key: ValueKey('gpu ${detail.gpu}'),
                      label: l10n.bottleGpu,
                      value: detail.gpu,
                      items: [
                        ('auto', l10n.bottleGpuAuto),
                        ('discrete', l10n.bottleGpuDiscrete),
                      ],
                      onChanged: isBusy
                          ? null
                          : (gpu) => bloc.add(BottleDetailEvent.setGpu(gpu)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            SettingsGroup(
              title: l10n.bottleGroupWindows,
              children: [
                SettingsRow(
                  title: l10n.bottleWindowsVersion,
                  trailing: SettingsPopup<String>(
                    key: ValueKey('windows ${detail.windows}'),
                    label: l10n.bottleWindowsVersion,
                    value: detail.windows,
                    items: [
                      for (final MapEntry(:key, :value) in windowsNames.entries)
                        (key, value),
                    ],
                    onChanged: isBusy || !detail.ready
                        ? null
                        : (version) =>
                              bloc.add(BottleDetailEvent.setWindows(version)),
                  ),
                ),
                SettingsRow(
                  title: l10n.bottleWindowsUser,
                  notes: [
                    detail.user.isEmpty
                        ? l10n.bottleWindowsUserDefault(detail.macUser)
                        : detail.user,
                  ],
                  trailing: OutlinedButton(
                    onPressed: isBusy ? null : () => _changeUser(context),
                    child: Text(l10n.bottleChangeUser),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            SettingsGroup(
              title: l10n.bottleGroupPerformance,
              children: [
                if (caps.gameMode)
                  _switch(
                    context,
                    'GameMode',
                    l10n.bottleGameModeNote,
                    detail.gamemode,
                    (value) => bloc.add(BottleDetailEvent.setGamemode(value)),
                  ),
                // EA1: the bottle's own variables, for every program in it.
                SettingsRow(
                  title: l10n.bottleEnv,
                  notes: [
                    detail.env.isEmpty
                        ? l10n.bottleEnvNone
                        : l10n.bottleEnvCount(detail.env.length),
                  ],
                  trailing: TextButton(
                    onPressed: isBusy
                        ? null
                        : () async {
                            final text = await showBottleEnvDialog(
                              context,
                              detail.env,
                            );
                            if (text != null) {
                              bloc.add(BottleDetailEvent.setEnv(text));
                            }
                          },
                    child: Text(l10n.bottleEnvEdit),
                  ),
                ),
              ],
            ),
          ],
        ),
        // PW5: the expert settings, folded until opened.
        if (advanced.isNotEmpty)
          CollapsibleSection(
            id: 'advanced',
            title: l10n.bottleSectionAdvanced,
            folded: true,
            children: [SettingsGroup(children: advanced)],
          ),
        DependenciesSection(bottle: detail.name, isOpen: isOpen),
        GamesSection(bottle: detail.name, settings: detail),
        CollapsibleSection(
          id: 'panels',
          title: l10n.bottleSectionTools,
          children: [
            SettingsGroup(
              children: [
                for (final (label, program, args) in panels(l10n))
                  SettingsRow(
                    title: label,
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: colors.onSurfaceVariant,
                    ),
                    color: isBusy || !detail.ready
                        ? colors.onSurfaceVariant
                        : null,
                    onTap: isBusy || !detail.ready
                        ? null
                        : () => library.add(
                            LibraryEvent.run(name, program, args),
                          ),
                  ),
              ],
            ),
          ],
        ),
        const GamepadsSection(),
        CollapsibleSection(
          id: 'details',
          grouped: true,
          title: l10n.bottleSectionDetails,
          children: [
            if (detail.exceptions.isNotEmpty) ...[
              Text(l10n.bottleExceptions, style: styles.caption),
              const SizedBox(height: AppSpacing.xs),
              for (final exception in detail.exceptions)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${exception.exe} → ${exception.backend}',
                        style: styles.body,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.bottleExceptionRemove(exception.exe),
                      // KA2: the tooltip is not the name on macOS.
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        semanticLabel: l10n.bottleExceptionRemove(
                          exception.exe,
                        ),
                      ),
                      onPressed: isBusy
                          ? null
                          : () => bloc.add(
                              BottleDetailEvent.removeException(exception.exe),
                            ),
                    ),
                  ],
                ),
              const SizedBox(height: AppSpacing.sm),
            ],
            Text(l10n.bottleLogs, style: styles.caption),
            const SizedBox(height: AppSpacing.xs),
            if (detail.logs.isEmpty)
              Text(l10n.bottleLogsEmpty, style: styles.bodySecondary),
            // KA2: a button that opens the log, read as its name and state.
            for (final log in detail.logs)
              Semantics(
                button: true,
                container: true,
                child: InkWell(
                  borderRadius: AppRadius.xsBorder,
                  onTap: () =>
                      showLogDialog(context, _logTitle(context, log), log.path),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _logTitle(context, log),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: styles.caption?.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                        Text(switch (log.exitCode) {
                          final code? => l10n.bottleLogExited(code),
                          null => l10n.bottleLogRunning,
                        }, style: styles.caption),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        SettingsGroup(
          title: l10n.bottleGroupManage,
          children: [
            // EA5: the found apps the user hid, which nothing else brings back.
            if (detail.hiddenApps.isNotEmpty)
              SettingsRow(
                title: l10n.bottleHiddenApps(detail.hiddenApps.length),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
                onTap: () => showHiddenAppsDialog(context, bloc),
              ),
            if (_native || detail.nativeInstalled)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: _moveEngine(context),
              ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    _duplicateButton(context),
                    _exportButton(context),
                    _deleteButton(context),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
