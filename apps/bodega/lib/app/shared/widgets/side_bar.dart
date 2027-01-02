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
import 'package:file_selector/file_selector.dart';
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

  /// V13: the file first; a file that is not a bottle is told by the shell.
  Future<void> _import(BuildContext context) async {
    final bottles = context.read<BottlesBloc>();
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: context.l10n.exportBottleFileType,
          extensions: const ['gz'],
        ),
      ],
    );
    if (file != null) bottles.add(BottlesEvent.import(file.path));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final styles = AppTextStyle(context);
    final l10n = context.l10n;
    final expanded = widget.expanded;
    final isMac = Theme.of(context).platform == TargetPlatform.macOS;
    final bottles = context.select((BottlesBloc bloc) => bloc.state.bottles);
    final importing = context.select(
      (BottlesBloc bloc) => bloc.state.importing,
    );
    final working = context.select((BottlesBloc bloc) => bloc.state.working);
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
              // AN1: a generic phone, never Google's robot.
              if (caps.androidGames)
                _section(
                  Icons.smartphone_rounded,
                  l10n.navAndroid,
                  AppRoute.android,
                  '/android',
                ),
              // LN9: rooms, to play LAN games with friends elsewhere.
              if (caps.lanPlay)
                _section(
                  Icons.groups_rounded,
                  l10n.navLan,
                  AppRoute.lan,
                  '/lan',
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
              _FooterButton(
                icon: Icons.add_rounded,
                label: l10n.navNewBottle,
                expanded: expanded,
                onTap: () => showNewBottleDialog(context),
              ),
              const SizedBox(height: AppSpacing.xs),
              _FooterButton(
                icon: Icons.file_download_outlined,
                label: importing ? l10n.bottleImporting : l10n.navImportBottle,
                expanded: expanded,
                onTap: importing || working ? null : () => _import(context),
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

/// A button at the foot of the bottle list, as wide as the list.
class _FooterButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool expanded;

  /// Null while it cannot be used.
  final VoidCallback? onTap;

  const _FooterButton({
    required this.icon,
    required this.label,
    required this.expanded,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final styles = AppTextStyle(context);
    final color = onTap == null
        ? colors.onSurface.withValues(alpha: 0.4)
        : colors.onSurface;
    // KA2, KA3: a named button; a tooltip only when no text shows.
    return TapTarget(
      label: label,
      onTap: onTap,
      tooltip: !expanded,
      // Ink paints on the nearest Material, which would sit under the
      // sidebar's own background and be hidden by it.
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: AppRadius.mdBorder,
          onTap: onTap,
          child: Ink(
            height: 28,
            decoration: BoxDecoration(
              color: colors.onSurface.withValues(alpha: 0.1),
              borderRadius: AppRadius.mdBorder,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: color),
                if (expanded) ...[
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: styles.body?.copyWith(
                        fontWeight: FontWeight.w500,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
