import 'package:bodega/app/bloc/bottle_detail/bottle_detail_bloc.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The apps Bodega found in the bottle that the user hid, each with Show
/// (EA5). It closes when the last one is back.
Future<void> showHiddenAppsDialog(
  BuildContext context,
  BottleDetailBloc bloc,
) => showDialog<void>(
  context: context,
  builder: (_) =>
      BlocProvider.value(value: bloc, child: const HiddenAppsDialog()),
);

class HiddenAppsDialog extends StatelessWidget {
  const HiddenAppsDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);

    return BlocConsumer<BottleDetailBloc, BottleDetailState>(
      listener: (context, state) {
        if (state.detail?.hiddenApps.isEmpty ?? true) {
          Navigator.of(context).maybePop();
        }
      },
      builder: (context, state) {
        final hidden = state.detail?.hiddenApps ?? const [];
        return AlertDialog(
          title: Text(l10n.bottleHiddenAppsTitle),
          content: SizedBox(
            width: 420,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final app in hidden)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(app.title, style: styles.body),
                    trailing: TextButton(
                      onPressed: state.isBusy
                          ? null
                          : () => context.read<BottleDetailBloc>().add(
                              BottleDetailEvent.showApp(app.key),
                            ),
                      child: Text(l10n.bottleHiddenAppsShow),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.commonClose),
            ),
          ],
        );
      },
    );
  }
}
