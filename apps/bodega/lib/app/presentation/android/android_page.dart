import 'dart:async';
import 'dart:io';

import 'package:bodega/app/bloc/android/android_bloc.dart';
import 'package:bodega/app/presentation/android/android_section.dart';
import 'package:bodega/app/shared/text/android_text.dart';
import 'package:bodega/app/shared/text/error_text.dart';
import 'package:bodega/app/shared/text/progress_text.dart';
import 'package:bodega/app/shared/widgets/confirm_dialog.dart';
import 'package:bodega/app/shared/widgets/copy_details_button.dart';
import 'package:bodega/app/shared/widgets/custom_loading.dart';
import 'package:bodega/app/shared/widgets/gradient_button.dart';
import 'package:bodega/app/shared/widgets/settings_group.dart';
import 'package:bodega/device/helpers/app_toast.dart';
import 'package:bodega/device/theme/color.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/domain/entities/android_live.dart';
import 'package:bodega/domain/entities/android_settings.dart';
import 'package:bodega/domain/entities/android_status.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

/// Android (android-support AN1, AN2, AN5, AN8 to AN10, AN12, AN17): what it
/// is and its install, and once here, the [AndroidSection] and its settings.
/// It reads the app-wide AndroidBloc.
class AndroidPage extends StatefulWidget {
  /// How often the page reads what is installed, and how Android shows now.
  static const pollEvery = Duration(seconds: 5);
  static const lookEvery = Duration(seconds: 1);

  const AndroidPage({super.key});

  @override
  State<AndroidPage> createState() => _AndroidPageState();
}

class _AndroidPageState extends State<AndroidPage> {
  late final AndroidBloc _bloc;
  late final Timer _poll, _look;

  /// AN12: the user's choice, never ticked beforehand.
  bool _google = false;

  @override
  void initState() {
    super.initState();
    final bloc = _bloc = context.read<AndroidBloc>()
      ..add(const AndroidEvent.load())
      // AN19: what was in front when the user left the section.
      ..add(const AndroidEvent.tell(AndroidOrder.back));
    _look = Timer.periodic(
      AndroidPage.lookEvery,
      (_) => bloc.add(const AndroidEvent.look()),
    );
    _poll = Timer.periodic(AndroidPage.pollEvery, (_) {
      if (bloc.state.step == null) bloc.add(const AndroidEvent.load());
    });
  }

  @override
  void dispose() {
    _poll.cancel();
    _look.cancel();
    _bloc.add(const AndroidEvent.tell(AndroidOrder.leave));
    super.dispose();
  }

  Future<void> _pickApps(BuildContext context) async {
    final bloc = context.read<AndroidBloc>();
    final files = await openFiles(
      acceptedTypeGroups: [
        XTypeGroup(
          label: context.l10n.androidFileType,
          extensions: androidExtensions,
        ),
      ],
    );
    if (files.isNotEmpty) {
      bloc.add(AndroidEvent.addApps([for (final file in files) file.path]));
    }
  }

  Future<void> _remove(
    BuildContext context,
    AndroidStatus status, {
    required bool everything,
  }) async {
    final bloc = context.read<AndroidBloc>();
    final l10n = context.l10n;
    final confirmed = await confirm(
      context,
      title: everything ? l10n.androidRemoveAll : l10n.androidRemoveEngine,
      message: everything
          ? l10n.androidRemoveAllConfirm(sizeText(l10n, status.bytes))
          : l10n.androidRemoveEngineConfirm,
      action: l10n.androidRemove,
    );
    if (confirmed) bloc.add(AndroidEvent.remove(everything: everything));
  }

  Future<void> _removeGoogle(BuildContext context) async {
    final bloc = context.read<AndroidBloc>();
    final l10n = context.l10n;
    final confirmed = await confirm(
      context,
      title: l10n.androidGoogleRemove,
      message: l10n.androidGoogleRemoveConfirm,
      action: l10n.androidRemove,
    );
    if (confirmed) bloc.add(const AndroidEvent.setGoogle(false));
  }

  /// What runs, how far it is, and Cancel while nothing has changed.
  Widget _progress(BuildContext context, AndroidState state) {
    final l10n = context.l10n;
    final step = state.step!;
    final fraction = state.fraction;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LinearProgressIndicator(value: fraction, minHeight: 3),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  fraction == null
                      ? androidStepText(l10n, step)
                      : l10n.androidStepPercent(
                          androidStepText(l10n, step),
                          (fraction * 100).floor(),
                        ),
                  style: AppTextStyle(context).body,
                ),
              ),
            ),
            if (step.cancellable)
              OutlinedButton(
                onPressed: () => context.read<AndroidBloc>().add(
                  const AndroidEvent.cancel(),
                ),
                child: Text(l10n.commonCancel),
              ),
          ],
        ),
      ],
    );
  }

  /// AN2, AN10, AN12: what it takes and its limits, before downloading.
  List<Widget> _install(
    BuildContext context,
    AndroidState state,
    AndroidStatus status,
  ) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);
    final busy = state.step != null;
    // Its engine was removed and the games stayed, or an install was cut.
    final disk = status.disk + (_google ? status.googleDisk : 0);
    return [
      Text(l10n.androidIntro, style: styles.body),
      const SizedBox(height: AppSpacing.lg),
      SettingsGroup(
        footer: l10n.androidHonest,
        children: [
          SettingsRow(
            leading: const SettingsIcon(
              Icons.download_rounded,
              AppColor.tileOrange,
            ),
            title: l10n.androidDownloadTitle(status.android),
            notes: [
              l10n.androidDownloadSize(
                sizeText(
                  l10n,
                  status.download + (_google ? status.googleDownload : 0),
                ),
                sizeText(l10n, disk),
              ),
              l10n.androidDownloadFrom,
            ],
          ),
          SettingsRow(
            leading: const SettingsIcon(
              Icons.storefront_rounded,
              AppColor.tileOrange,
            ),
            title: l10n.androidWithGoogle,
            notes: [l10n.androidGoogleNote],
            trailing: Semantics(
              label: l10n.androidWithGoogle,
              child: SettingsSwitch(
                value: _google,
                onChanged: busy
                    ? null
                    : (value) => setState(() => _google = value),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.xl),
      if (busy) ...[
        _progress(context, state),
        const SizedBox(height: AppSpacing.xs),
        Text(l10n.androidKept, style: styles.caption),
      ] else
        Align(
          alignment: Alignment.centerLeft,
          child: GradientButton(
            label: l10n.androidInstall,
            icon: Icons.download_rounded,
            onPressed: () => context.read<AndroidBloc>().add(
              AndroidEvent.install(google: _google),
            ),
          ),
        ),
    ];
  }

  /// AN17: each choice is saved at once, and says when Android must restart.
  List<Widget> _performance(BuildContext context, AndroidState state) {
    final l10n = context.l10n;
    final settings = state.settings;
    if (settings == null) return const [];
    final bloc = context.read<AndroidBloc>();
    Widget row(
      IconData icon,
      String title,
      int value,
      List<(int, String)> items,
      AndroidSettings Function(int value) change,
    ) => SettingsRow(
      leading: SettingsIcon(icon, AppColor.tileBlue),
      title: title,
      trailing: SettingsPopup<int>(
        label: title,
        value: value,
        items: items,
        onChanged: (value) => bloc.add(AndroidEvent.settings(change(value))),
      ),
    );
    return [
      SettingsGroup(
        footer: l10n.androidSettingsNote,
        children: [
          row(
            Icons.aspect_ratio_rounded,
            l10n.androidResolution,
            settings.height,
            [
              for (final height in settings.heights)
                (height, '${height * 16 ~/ 9} × $height'),
            ],
            (value) => settings.copyWith(height: value),
          ),
          row(Icons.speed_rounded, l10n.androidFps, settings.fps, [
            for (final fps in settings.fpsChoices) (fps, '$fps'),
          ], (value) => settings.copyWith(fps: value)),
          row(Icons.memory_rounded, l10n.androidMemory, settings.memory, [
            for (final memory in settings.memories)
              (memory, l10n.sizeGigabytes(memory / 1024)),
          ], (value) => settings.copyWith(memory: value)),
          row(
            Icons.developer_board_rounded,
            l10n.androidCores,
            settings.cores,
            [for (final cores in settings.coreChoices) (cores, '$cores')],
            (value) => settings.copyWith(cores: value),
          ),
          if (settings.restart)
            SettingsRow(
              title: l10n.androidRestartNeeded,
              notes: [l10n.androidRestartNote],
              trailing: FilledButton(
                onPressed: () => bloc
                  ..add(const AndroidEvent.tell(AndroidOrder.restart))
                  ..add(const AndroidEvent.settings()),
                child: Text(l10n.androidRestart),
              ),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.xl),
    ];
  }

  List<Widget> _installed(
    BuildContext context,
    AndroidState state,
    AndroidStatus status,
  ) {
    final l10n = context.l10n;
    final bloc = context.read<AndroidBloc>();
    final busy = state.step != null;
    return [
      ..._performance(context, state),
      SettingsGroup(
        footer: l10n.androidHonest,
        children: [
          SettingsRow(
            leading: const SettingsIcon(
              Icons.install_mobile_rounded,
              AppColor.tileOrange,
            ),
            title: l10n.androidAddApp,
            notes: [l10n.androidAddAppNote],
            trailing: OutlinedButton(
              onPressed: busy ? null : () => _pickApps(context),
              child: Text(l10n.commonChooseFile),
            ),
          ),
          SettingsRow(
            leading: const SettingsIcon(
              Icons.storefront_rounded,
              AppColor.tileOrange,
            ),
            title: 'Google Play',
            notes: [
              l10n.androidGoogleNote,
              if (!status.google)
                l10n.androidDownloadSize(
                  sizeText(l10n, status.googleDownload),
                  sizeText(l10n, status.googleDisk),
                ),
            ],
            trailing: OutlinedButton(
              onPressed: busy
                  ? null
                  : status.google
                  ? () => _removeGoogle(context)
                  : () => bloc.add(const AndroidEvent.setGoogle(true)),
              child: Text(
                status.google ? l10n.androidRemove : l10n.commonInstall,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.xl),
      SettingsGroup(
        children: [
          SettingsRow(
            leading: const SettingsIcon(
              Icons.memory_rounded,
              AppColor.tileOrange,
            ),
            title: l10n.androidVersions(status.engine!, status.android),
            notes: [l10n.androidTakes(sizeText(l10n, status.bytes))],
            below: [
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  if (status.running)
                    OutlinedButton(
                      onPressed: busy
                          ? null
                          : () => bloc.add(const AndroidEvent.stop()),
                      child: Text(l10n.androidStop),
                    ),
                  if (status.updatable)
                    FilledButton(
                      onPressed: busy
                          ? null
                          : () => bloc.add(const AndroidEvent.install()),
                      child: Text(l10n.androidUpdate(status.newEngine)),
                    ),
                  OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => _remove(context, status, everything: false),
                    child: Text(l10n.androidRemoveEngine),
                  ),
                  OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => _remove(context, status, everything: true),
                    child: Text(l10n.androidRemoveAll),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ];
  }

  /// A page of text and settings, as wide as is comfortable to read.
  Widget _column(List<Widget> children) => ListView(
    // KA7: what the page keys scroll.
    primary: true,
    padding: const EdgeInsets.all(AppSpacing.xxl),
    children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);
    return Scaffold(
      body: MultiBlocListener(
        listeners: [
          BlocListener<AndroidBloc, AndroidState>(
            listenWhen: (previous, current) => previous.added != current.added,
            listener: (context, _) =>
                AppToast.success(context, context.l10n.androidAppAdded),
          ),
          BlocListener<AndroidBloc, AndroidState>(
            listenWhen: (previous, current) =>
                previous.screenshot != current.screenshot,
            listener: (context, state) {
              AppToast.success(context, context.l10n.androidScreenshotSaved);
              launchUrl(Uri.directory(File(state.screenshot!).parent.path));
            },
          ),
        ],
        child: BlocBuilder<AndroidBloc, AndroidState>(
          builder: (context, state) {
            final status = state.status;
            if (status == null && state.error == null) {
              return const CustomLoading();
            }
            if (status != null &&
                status.installed &&
                status.needsMacos == null) {
              return AndroidSection(
                state: state,
                status: status,
                progress: state.step == null ? null : _progress(context, state),
                onInstall: state.step == null ? () => _pickApps(context) : null,
                settings: _column([
                  Text(l10n.androidSettings, style: styles.screenTitle),
                  const SizedBox(height: AppSpacing.lg),
                  ..._installed(context, state, status),
                ]),
              );
            }
            return _column([
              Text(l10n.navAndroid, style: styles.screenTitle),
              if (state.error case final error?) ...[
                const SizedBox(height: AppSpacing.md),
                SelectableText(
                  error.localized(l10n),
                  style: styles.body?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
                CopyDetailsButton(error: error),
              ],
              const SizedBox(height: AppSpacing.lg),
              if (status?.needsMacos case final version?)
                Text(l10n.androidNeedsMacos(version), style: styles.body)
              else if (status != null)
                ..._install(context, state, status),
            ]);
          },
        ),
      ),
    );
  }
}
