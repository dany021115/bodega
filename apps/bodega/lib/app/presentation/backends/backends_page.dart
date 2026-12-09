import 'package:bodega/app/bloc/backends/backends_bloc.dart';
import 'package:bodega/app/bloc/setup/setup_bloc.dart';
import 'package:bodega/app/bloc/storage/storage_bloc.dart';
import 'package:bodega/app/presentation/backends/widgets/backend_card.dart';
import 'package:bodega/app/presentation/backends/widgets/engine_card.dart';
import 'package:bodega/app/presentation/backends/widgets/general_settings.dart';
import 'package:bodega/app/presentation/backends/widgets/storage_settings.dart';
import 'package:bodega/app/shared/text/error_text.dart';
import 'package:bodega/app/shared/widgets/copy_details_button.dart';
import 'package:bodega/app/shared/widgets/custom_loading.dart';
import 'package:bodega/app/shared/widgets/settings_group.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class BackendsPage extends StatefulWidget {
  const BackendsPage({super.key});

  @override
  State<BackendsPage> createState() => _BackendsPageState();
}

class _BackendsPageState extends State<BackendsPage> {
  @override
  void initState() {
    super.initState();
    context.read<BackendsBloc>().add(const BackendsEvent.load());
    context.read<StorageBloc>().add(const StorageEvent.load());
  }

  @override
  Widget build(BuildContext context) {
    final styles = AppTextStyle(context);
    final caps = context.read<SetupBloc>().state.capabilities;

    return Scaffold(
      body: BlocBuilder<BackendsBloc, BackendsState>(
        builder: (context, state) {
          if (state.isLoading) return const CustomLoading();

          // KA7: the route's primary list, which Page Up/Down, Home and End
          // scroll when nothing has focus.
          return ListView(
            primary: true,
            padding: const EdgeInsets.all(AppSpacing.xxl),
            children: [
              // As wide as System Settings' panes, whatever the window is.
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(context.l10n.navBackends, style: styles.screenTitle),
                      if (state.error case final error?) ...[
                        const SizedBox(height: AppSpacing.md),
                        SelectableText(
                          error.localized(context.l10n),
                          style: styles.body?.copyWith(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                        CopyDetailsButton(error: error),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                      const GeneralSettings(),
                      const SizedBox(height: AppSpacing.xl),
                      const StorageSettings(),
                      // The native engine, then the Rosetta engine's graphics,
                      // only where this Mac could run it (MA5).
                      if (state.mach9 case final mach9?) ...[
                        const SizedBox(height: AppSpacing.xl),
                        SettingsGroup(
                          children: [EngineCard(runtime: mach9, state: state)],
                        ),
                      ],
                      const SizedBox(height: AppSpacing.xl),
                      SettingsGroup(
                        title: state.mach9 == null
                            ? null
                            : context.l10n.backendsRosettaGraphics,
                        children: [
                          for (final backend in state.backends)
                            if (backend.name == 'd3dmetal'
                                ? caps.d3dmetal
                                // F-16: one Bodega cannot install (dxvk9 has
                                // no pin) shows only once it is there.
                                : backend.installed || backend.downloadable)
                              BackendCard(backend: backend, state: state),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
