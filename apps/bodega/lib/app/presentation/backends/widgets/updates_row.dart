import 'package:bodega/app/bloc/update/update_bloc.dart';
import 'package:bodega/app/shared/widgets/app_version.dart';
import 'package:bodega/app/shared/widgets/settings_group.dart';
import 'package:bodega/device/theme/color.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// The release page of [version], whose notes say what it brought.
Uri releaseNotesPage(String version) =>
    Uri.parse('https://github.com/dany021115/bodega/releases/tag/v$version');

/// Looks for a newer version on demand, in the general settings. A newer one
/// opens the same dialog as at start.
class UpdatesRow extends StatelessWidget {
  const UpdatesRow({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<UpdateBloc>().state;
    final checking = state.check == UpdateCheck.checking;

    return FutureBuilder<PackageInfo>(
      future: AppVersion.info,
      builder: (context, info) => SettingsRow(
        leading: const SettingsIcon(
          Icons.system_update_alt_rounded,
          AppColor.tileGreen,
        ),
        title: l10n.settingsUpdates,
        // F-22: the version is a line under the title, as the others are.
        notes: [
          if (info.data?.version case final version?)
            l10n.appVersionLabel(version),
          ?switch (state.check) {
            UpdateCheck.checking => l10n.settingsUpdatesChecking,
            UpdateCheck.upToDate => l10n.settingsUpdatesLatest,
            UpdateCheck.failed => l10n.settingsUpdatesFailed,
            UpdateCheck.idle => null,
          },
        ],
        trailing: Wrap(
          spacing: 4,
          children: [
            // What the running version brought, on its release page.
            TextButton(
              onPressed: () async => launchUrl(
                releaseNotesPage((await PackageInfo.fromPlatform()).version),
              ),
              child: Text(l10n.settingsUpdatesNotes),
            ),
            TextButton(
              onPressed: checking || state.isBusy
                  ? null
                  : () => context.read<UpdateBloc>().add(
                      const UpdateEvent.check(),
                    ),
              child: Text(l10n.settingsUpdatesCheck),
            ),
          ],
        ),
      ),
    );
  }
}
