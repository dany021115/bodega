import 'package:bodega/app/bloc/update/update_bloc.dart';
import 'package:bodega/app/shared/widgets/app_version.dart';
import 'package:bodega/app/shared/widgets/settings_group.dart';
import 'package:bodega/device/theme/color.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Looks for a newer version on demand, in the general settings. A newer one
/// opens the same dialog as at start.
class UpdatesRow extends StatelessWidget {
  const UpdatesRow({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<UpdateBloc>().state;
    final checking = state.check == UpdateCheck.checking;

    return SettingsRow(
      leading: const SettingsIcon(
        Icons.system_update_alt_rounded,
        AppColor.tileGreen,
      ),
      title: l10n.settingsUpdates,
      notes: [
        ?switch (state.check) {
          UpdateCheck.checking => l10n.settingsUpdatesChecking,
          UpdateCheck.upToDate => l10n.settingsUpdatesLatest,
          UpdateCheck.failed => l10n.settingsUpdatesFailed,
          UpdateCheck.idle => null,
        },
      ],
      below: const [AppVersion(compact: false)],
      trailing: TextButton(
        onPressed: checking || state.isBusy
            ? null
            : () => context.read<UpdateBloc>().add(const UpdateEvent.check()),
        child: Text(l10n.settingsUpdatesCheck),
      ),
    );
  }
}
