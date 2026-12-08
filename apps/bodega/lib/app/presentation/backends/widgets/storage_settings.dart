import 'package:bodega/app/bloc/backends/backends_bloc.dart';
import 'package:bodega/app/bloc/dependencies/dependencies_bloc.dart';
import 'package:bodega/app/bloc/install/install_bloc.dart';
import 'package:bodega/app/bloc/storage/storage_bloc.dart';
import 'package:bodega/app/shared/text/error_text.dart';
import 'package:bodega/app/shared/text/progress_text.dart';
import 'package:bodega/app/shared/widgets/confirm_dialog.dart';
import 'package:bodega/app/shared/widgets/copy_details_button.dart';
import 'package:bodega/app/shared/widgets/settings_group.dart';
import 'package:bodega/device/theme/color.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

/// Where Bodega keeps its data, and the cache of what it downloaded (V15).
class StorageSettings extends StatelessWidget {
  const StorageSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<StorageBloc>().state;
    // Emptying the cache would take the files from under any of these.
    final installing = context.select((InstallBloc b) => b.state.isRunning);
    final backend = context.select((BackendsBloc b) => b.state.busy != null);
    final runtimes = context.select((DependenciesBloc b) => b.state.isBusy);
    final busy = installing || backend || runtimes;
    final folder = state.folder;

    void reload(BuildContext context, Object? _) =>
        context.read<StorageBloc>().add(const StorageEvent.load());

    // What just finished downloading changed the size.
    return MultiBlocListener(
      listeners: [
        BlocListener<InstallBloc, InstallState>(
          listenWhen: (before, now) => before.isRunning && !now.isRunning,
          listener: reload,
        ),
        BlocListener<BackendsBloc, BackendsState>(
          listenWhen: (before, now) => before.busy != null && now.busy == null,
          listener: reload,
        ),
        BlocListener<DependenciesBloc, DependenciesState>(
          listenWhen: (before, now) => before.isBusy && !now.isBusy,
          listener: reload,
        ),
      ],
      child: SettingsGroup(
        title: l10n.settingsStorage,
        children: [
          SettingsRow(
            leading: const SettingsIcon(
              Icons.folder_rounded,
              AppColor.tileBlue,
            ),
            title: l10n.settingsDataFolder,
            notes: [?folder],
            trailing: TextButton(
              onPressed: folder == null
                  ? null
                  : () => launchUrl(Uri.directory(folder)),
              child: Text(l10n.settingsDataFolderOpen),
            ),
          ),
          SettingsRow(
            leading: const SettingsIcon(
              Icons.download_rounded,
              AppColor.tileGreen,
            ),
            title: l10n.settingsDownloads,
            notes: [
              sizeText(l10n, state.downloads),
              if (busy) l10n.settingsDownloadsBusy,
            ],
            trailing: TextButton(
              onPressed: busy || state.downloads == 0
                  ? null
                  : () => _empty(context),
              child: Text(l10n.settingsDownloadsEmpty),
            ),
            below: [
              if (state.error case final error?) ...[
                SelectableText(
                  error.localized(l10n),
                  style: AppTextStyle(context).caption
                      ?.copyWith(color: Theme.of(context).colorScheme.error),
                ),
                CopyDetailsButton(error: error),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _empty(BuildContext context) async {
    final l10n = context.l10n;
    final bloc = context.read<StorageBloc>();
    final yes = await confirm(
      context,
      title: l10n.settingsDownloadsConfirmTitle,
      message: l10n.settingsDownloadsConfirm,
      action: l10n.settingsDownloadsConfirmAction,
    );
    if (yes) bloc.add(const StorageEvent.clearDownloads());
  }
}
