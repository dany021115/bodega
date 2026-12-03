import 'package:bodega/app/shared/widgets/tap_target.dart';
import 'package:bodega/app/bloc/bottles/bottles_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/bloc/setup/setup_bloc.dart';
import 'package:bodega/app/presentation/bottles/new_bottle_dialog.dart';
import 'package:bodega/app/router.dart';
import 'package:bodega/app/shared/widgets/app_version.dart';
import 'package:bodega/app/shared/widgets/bottle_row.dart';
import 'package:bodega/app/shared/widgets/language_menu.dart';
import 'package:bodega/app/shared/widgets/side_bar_item.dart';
import 'package:bodega/device/router/manager.dart';
import 'package:bodega/device/theme/radius.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:bodega/resources/assets_images.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class SideBar extends StatefulWidget {
  /// The current path, which says what is selected.
  final String location;
  final bool expanded;

  const SideBar({super.key, required this.location, required this.expanded});

  @override
  State<SideBar> createState() => _SideBarState();
}

class _SideBarState extends State<SideBar> {
  @override
  void initState() {
    super.initState();
    context.read<BottlesBloc>().add(const BottlesEvent.load());
    // It also starts watching what is already open, whichever page comes first.
    context.read<LibraryBloc>().add(const LibraryEvent.load());
  }

  Widget _section(IconData icon, String label, AppRoute route, String prefix) =>
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
        child: SideBarItem(
          icon: icon,
          label: label,
          selected: widget.location.startsWith(prefix),
          expanded: widget.expanded,
          onTap: () => RouterManager.go(route, context: context),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final styles = AppTextStyle(context);
    final l10n = context.l10n;
    final expanded = widget.expanded;
    final isMac = Theme.of(context).platform == TargetPlatform.macOS;
    final bottles = context.select((BottlesBloc bloc) => bloc.state.bottles);
    final apps = context.select((LibraryBloc bloc) => bloc.state.apps);
    final loading = context.select((LibraryBloc bloc) => bloc.state.isLoading);
    final open = context.select((LibraryBloc bloc) => bloc.state.open);
    // Known before the shell shows: the host check comes first.
    final caps = context.read<SetupBloc>().state.capabilities;

    final counts = <String, int>{};
    for (final app in apps) {
      counts[app.bottle] = (counts[app.bottle] ?? 0) + 1;
    }

    return Container(
      // On macOS it holds the window's three buttons, folded too (AD7).
      width: expanded ? 220 : (isMac ? 78 : 60),
      // AD5: it floats over the window.
      margin: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outline.withValues(alpha: 0.35)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.only(
                  // Under the window's buttons, which lie over it (AD7).
                  top: isMac ? 28 : 0,
                  left: expanded ? AppSpacing.md : 0,
                  bottom: AppSpacing.lg,
                ),
                child: Row(
                  mainAxisAlignment: expanded
                      ? MainAxisAlignment.start
                      : MainAxisAlignment.center,
                  children: [
                    Image.asset(
                      AssetsImages.logo,
                      width: 32,
                      height: 32,
                      excludeFromSemantics: true,
                    ),
                    if (expanded) ...[
                      const SizedBox(width: AppSpacing.md),
                      Text('Bodega', style: styles.sectionTitle),
                    ],
                  ],
                ),
              ),
              _section(
                Icons.apps_rounded,
                l10n.navLibrary,
                AppRoute.library,
                '/library',
              ),
              _section(
                Icons.tune_rounded,
                l10n.navGames,
                AppRoute.games,
                '/games',
              ),
              // The other place that holds games, on a host that opens them.
              // A generic gamepad: never a Nintendo mark.
              if (caps.switchGames)
                _section(
                  Icons.videogame_asset_rounded,
                  l10n.navSwitch,
                  AppRoute.switchGames,
                  '/switch',
                ),
              const SizedBox(height: AppSpacing.sm),
              if (expanded)
                Padding(
                  padding: const EdgeInsets.only(
                    left: AppSpacing.md,
                    bottom: AppSpacing.xs,
                  ),
                  child: Text(l10n.navBottles, style: styles.label),
                )
              else
                const Divider(),
              // The same dialog as the library's empty state: a bottle is
              // always created the same way.
              // KA2, KA3: a named button; a tooltip only when no text shows.
              TapTarget(
                label: l10n.navNewBottle,
                onTap: () => showNewBottleDialog(context),
                tooltip: !expanded,
                // Ink paints on the nearest Material, which would sit under the
                // sidebar's own background and be hidden by it.
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: AppRadius.mdBorder,
                    onTap: () => showNewBottleDialog(context),
                    child: Ink(
                      height: 28,
                      decoration: BoxDecoration(
                        color: colors.onSurface.withValues(alpha: 0.1),
                        borderRadius: AppRadius.mdBorder,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_rounded,
                            size: 16,
                            color: colors.onSurface,
                          ),
                          if (expanded) ...[
                            const SizedBox(width: AppSpacing.xs),
                            Flexible(
                              child: Text(
                                l10n.navNewBottle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: styles.body?.copyWith(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: ListView.builder(
                  itemCount: bottles.length,
                  itemBuilder: (context, index) {
                    final bottle = bottles[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: BottleRow(
                        bottle: bottle,
                        expanded: expanded,
                        isOpen: open.contains(bottle.name),
                        selected: widget.location == '/bottles/${bottle.name}',
                        appCount: loading ? null : counts[bottle.name] ?? 0,
                        onTap: () => RouterManager.go(
                          AppRoute.bottleDetail,
                          params: {'name': bottle.name},
                          context: context,
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              _section(
                Icons.settings_rounded,
                l10n.navBackends,
                AppRoute.backends,
                '/backends',
              ),
              // A menu, not a page: it is never the selected item.
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: LanguageMenu(expanded: expanded),
              ),
              const SizedBox(height: AppSpacing.xs),
              AppVersion(compact: !expanded),
            ],
          ),
        ),
      ),
    );
  }
}
