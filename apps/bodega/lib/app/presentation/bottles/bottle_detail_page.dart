import 'package:bodega/app/bloc/app_games/app_games_bloc.dart';
import 'package:bodega/app/bloc/bottle_detail/bottle_detail_bloc.dart';
import 'package:bodega/app/bloc/dependencies/dependencies_bloc.dart';
import 'package:bodega/app/bloc/bottles/bottles_bloc.dart';
import 'package:bodega/app/bloc/gamepads/gamepads_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/bloc/sections/sections_bloc.dart';
import 'package:bodega/app/bloc/setup/setup_bloc.dart';
import 'package:bodega/app/bloc/view_mode/view_mode_bloc.dart';
import 'package:bodega/app/presentation/add_app/add_app_dialog.dart';
import 'package:bodega/app/presentation/bottles/widgets/bottle_column.dart';
import 'package:bodega/app/presentation/bottles/widgets/bottle_empty_apps.dart';
import 'package:bodega/app/presentation/bottles/widgets/library_toggle.dart';
import 'package:bodega/app/presentation/bottles/widgets/run_options_dialog.dart';
import 'package:bodega/app/presentation/library/widgets/edit_app_dialog.dart';
import 'package:bodega/app/presentation/library/widgets/native_options_dialog.dart';
import 'package:bodega/app/presentation/library/widgets/ports_dialog.dart';
import 'package:bodega/app/router.dart';
import 'package:bodega/app/shared/graphics_of.dart';
import 'package:bodega/app/shared/text/app_text.dart';
import 'package:bodega/app/shared/text/backend_text.dart';
import 'package:bodega/app/shared/text/error_text.dart';
import 'package:bodega/app/shared/widgets/app_card.dart';
import 'package:bodega/app/shared/widgets/app_menu.dart';
import 'package:bodega/app/shared/widgets/app_row.dart';
import 'package:bodega/app/shared/widgets/custom_loading.dart';
import 'package:bodega/app/shared/widgets/empty_state.dart';
import 'package:bodega/app/shared/widgets/gradient_button.dart';
import 'package:bodega/app/shared/widgets/resizable_panel.dart';
import 'package:bodega/app/shared/widgets/view_toggle.dart';
import 'package:bodega/device/helpers/app_toast.dart';
import 'package:bodega/device/router/manager.dart';
import 'package:bodega/device/theme/radius.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/di.dart';
import 'package:bodega/domain/entities/bottle_detail.dart';
import 'package:bodega/domain/entities/library_app.dart';
import 'package:bodega/domain/entities/runtime_kind.dart';
import 'package:bodega/domain/entities/run_hint.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class BottleDetailPage extends StatelessWidget {
  final String name;

  const BottleDetailPage({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      // One bloc per bottle, even if the page is reused for another one.
      key: ValueKey(name),
      providers: [
        BlocProvider(
          create: (_) =>
              getIt<BottleDetailBloc>()..add(BottleDetailEvent.load(name)),
        ),
        BlocProvider(
          create: (_) => getIt<GamepadsBloc>()..add(const GamepadsEvent.load()),
        ),
        BlocProvider(create: (_) => getIt<AppGamesBloc>()),
      ],
      child: BottleDetailView(name: name),
    );
  }
}

/// The applications in the center and the bottle's panel at the right. Below
/// [wideFrom] the panel goes under the applications (design §6).
class BottleDetailView extends StatelessWidget {
  static const double wideFrom = 760;

  /// The panel's name among the folded sections, which are remembered (AD10).
  static const String panelSection = 'panel';

  final String name;

  const BottleDetailView({super.key, required this.name});

  void _setInLibrary(BuildContext context, LibraryApp app) {
    context.read<BottleDetailBloc>().add(
      BottleDetailEvent.setInLibrary(app.key, !app.inLibrary),
    );
    context.read<LibraryBloc>().add(const LibraryEvent.load());
  }

  /// Opens the menu beside the menu button that [anchor] is.
  Future<void> _menu(
    BuildContext anchor,
    BottleDetail detail,
    LibraryApp app,
  ) async {
    final action = await showAppMenu(
      anchor,
      inLibrary: app.inLibrary,
      hud: app.hud,
      native: app.nativeEngine,
      rosetta: app.nativeEngine && app.outsideBottle,
      running:
          anchor
              .read<LibraryBloc>()
              .state
              .running[detail.name]
              ?.contains(app.key) ??
          false,
    );
    if (action == null || !anchor.mounted) return;

    switch (action) {
      case AppMenuAction.open:
        anchor.read<LibraryBloc>().add(LibraryEvent.open(detail.name, app.key));
      case AppMenuAction.edit:
        await showEditApp(anchor, app);
      case AppMenuAction.options:
        showRunOptions(
          anchor,
          bottle: detail.name,
          backends: detail.installedBackends,
          runtime: detail.runtime,
          program: app.exe,
          args: app.args,
          env: app.env,
          title: app.title,
        );
      case AppMenuAction.ports:
        await showPorts(anchor, app);
      case AppMenuAction.hud:
        anchor.read<BottleDetailBloc>().add(
          BottleDetailEvent.setHud(app.key, !app.hud),
        );
      case AppMenuAction.native:
        final bloc = anchor.read<BottleDetailBloc>();
        await showNativeOptions(anchor, app);
        // The bottle's own list of apps holds the options too.
        bloc.add(BottleDetailEvent.load(detail.name));
      case AppMenuAction.rosetta:
        anchor.read<LibraryBloc>().add(
          LibraryEvent.openWithRosetta(detail.name, app.key),
        );
      case AppMenuAction.library:
        _setInLibrary(anchor, app);
      case AppMenuAction.hide:
        anchor.read<BottleDetailBloc>().add(BottleDetailEvent.hideApp(app.key));
        anchor.read<LibraryBloc>().add(const LibraryEvent.load());
    }
  }

  Widget _app(
    BuildContext context,
    BottleDetail detail,
    LibraryApp app, {
    required bool isGrid,
    required bool running,
  }) {
    void open() => context.read<LibraryBloc>().add(
      LibraryEvent.open(detail.name, app.key),
    );
    final toggle = LibraryToggle(
      inLibrary: app.inLibrary,
      onPressed: () => _setInLibrary(context, app),
    );

    // The builder gives the card or row its own context, to place its menu.
    return Builder(
      builder: (itemContext) {
        void menu(BuildContext button) => _menu(button, detail, app);
        void stop() => context.read<LibraryBloc>().add(
          LibraryEvent.stop(detail.name, app.key),
        );
        final found = graphicsOf(itemContext, detail.name, app.exe);
        final graphics = found == null
            ? null
            : graphicsLabelText(itemContext.l10n, found);
        final facts = programFactsText(
          itemContext.l10n,
          app,
          graphics,
          nativeHere: itemContext
              .read<SetupBloc>()
              .state
              .capabilities
              .nativeEngine,
        );
        return isGrid
            ? AppCard(
                key: ValueKey(app.key),
                app: app,
                running: running,
                onStop: stop,
                onPlay: open,
                footerChip: toggle,
                graphics: facts,
                onMenu: menu,
              )
            : Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: AppRow(
                  key: ValueKey(app.key),
                  app: app,
                  running: running,
                  onStop: stop,
                  onPlay: open,
                  footerChip: toggle,
                  graphics: facts,
                  onMenu: menu,
                ),
              );
      },
    );
  }

  Widget _center(
    BuildContext context,
    BottleDetail detail, {
    required bool isBusy,
  }) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);
    final isGrid = context.select((ViewModeBloc bloc) => bloc.state.isGrid);
    final running = context.select(
      (LibraryBloc bloc) => bloc.state.running[detail.name] ?? const <String>{},
    );
    final inLibrary = detail.apps.where((app) => app.inLibrary).length;
    final canAdd = detail.ready && !isBusy;
    final panelHidden = _panelHidden(context);
    Future<void> add() async {
      final key = await showAddAppDialog(
        context,
        bottle: detail.name,
        native: detail.runtime == RuntimeKind.mach9,
      );
      if (key != null && context.mounted) {
        context.read<DependenciesBloc>().add(
          DependenciesEvent.offer(detail.name, key),
        );
      }
    }

    final apps = detail.apps.isEmpty
        ? BottleEmptyApps(onAdd: canAdd ? add : null)
        : isGrid
        // The same cells as the library's grid, so the cards are the same.
        ? GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 220,
              mainAxisExtent: AppCard.extent(context),
              crossAxisSpacing: AppSpacing.md,
              mainAxisSpacing: AppSpacing.md,
            ),
            itemCount: detail.apps.length,
            itemBuilder: (context, index) => _app(
              context,
              detail,
              detail.apps[index],
              isGrid: true,
              running: running.contains(detail.apps[index].key),
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final app in detail.apps)
                _app(
                  context,
                  detail,
                  app,
                  isGrid: false,
                  running: running.contains(app.key),
                ),
            ],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.bottleDetailTitle, style: styles.screenTitle),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    l10n.bottleDetailSummary(
                      l10n.bottleAppCount(detail.apps.length),
                      detail.name,
                      inLibrary,
                    ),
                    style: styles.bodySecondary,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            ViewToggle(
              isGrid: isGrid,
              onChanged: (value) =>
                  context.read<ViewModeBloc>().add(ViewModeEvent.set(value)),
            ),
            const SizedBox(width: AppSpacing.md),
            GradientButton(
              label: l10n.bottleDetailAddApp,
              icon: Icons.add_rounded,
              onPressed: canAdd ? add : null,
            ),
            const SizedBox(width: AppSpacing.sm),
            IconButton(
              tooltip: panelHidden
                  ? l10n.bottleShowPanel
                  : l10n.bottleHidePanel,
              isSelected: !panelHidden,
              iconSize: 20,
              visualDensity: VisualDensity.compact,
              // KA2: the tooltip is not the name on macOS.
              icon: Icon(
                Icons.view_sidebar_outlined,
                semanticLabel: l10n.bottleShowPanel,
              ),
              selectedIcon: Icon(
                Icons.view_sidebar_rounded,
                semanticLabel: l10n.bottleHidePanel,
              ),
              onPressed: () => context.read<SectionsBloc>().add(
                const SectionsEvent.toggle(panelSection),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        apps,
      ],
    );
  }

  bool _panelHidden(BuildContext context) => context.select(
    (SectionsBloc bloc) => bloc.state.collapsed.contains(panelSection),
  );

  Widget _panel(BuildContext context, Widget child, {required bool wide}) {
    final colors = Theme.of(context).colorScheme;

    if (wide) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          border: Border(left: BorderSide(color: colors.outlineVariant)),
        ),
        // ListTile paints on the nearest Material: this one sits above the
        // colored box, so the tiles' ink isn't hidden by it.
        child: Material(
          type: MaterialType.transparency,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: child,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: AppRadius.lgBorder,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: child,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isOpen = context.select(
      (LibraryBloc bloc) => bloc.state.open.contains(name),
    );
    final panelHidden = _panelHidden(context);
    final panelPart = context.select((SectionsBloc bloc) => bloc.state.panel);
    final hints = context.select(
      (LibraryBloc bloc) => bloc.state.hints[name] ?? const <RunHint>[],
    );

    // Whatever changes the apps (an install, the add-app dialog, a program that
    // makes a shortcut) goes through LibraryBloc: this page follows it.
    return BlocListener<LibraryBloc, LibraryState>(
      listenWhen: (previous, current) => previous.apps != current.apps,
      listener: (context, _) {
        context.read<BottleDetailBloc>().add(BottleDetailEvent.load(name));
        context.read<DependenciesBloc>().add(DependenciesEvent.load(name));
      },
      child: MultiBlocListener(
        listeners: [
          // F-24: an app the bottle found by itself, as a Steam game, reaches
          // the library and the sidebar's count.
          BlocListener<BottleDetailBloc, BottleDetailState>(
            listenWhen: (previous, current) =>
                previous.detail?.apps.length != current.detail?.apps.length,
            listener: (context, state) {
              final library = context.read<LibraryBloc>();
              final known = library.state.apps
                  .where((app) => app.bottle == name)
                  .length;
              if (state.detail case final detail?
                  when detail.apps.length != known) {
                library.add(const LibraryEvent.load());
              }
            },
          ),
          BlocListener<BottleDetailBloc, BottleDetailState>(
            // PA8: a move ended well; its bottle is another kind now.
            listenWhen: (previous, current) => previous.moves != current.moves,
            listener: (context, state) {
              final l10n = context.l10n;
              context.read<BottlesBloc>().add(const BottlesEvent.load());
              context.read<LibraryBloc>().add(const LibraryEvent.load());
              final runtimes = state.reinstall.join(', ');
              AppToast.success(context, switch ((
                state.moveTarget,
                state.reinstall.isEmpty,
              )) {
                (RuntimeKind.mach9, true) => l10n.bottleMoved(name),
                (RuntimeKind.mach9, false) => l10n.bottleMovedReinstall(
                  name,
                  runtimes,
                ),
                (RuntimeKind.bodega, true) => l10n.bottleMovedRosetta(name),
                (RuntimeKind.bodega, false) => l10n.bottleMovedReinstallRosetta(
                  name,
                  runtimes,
                ),
              });
            },
          ),
        ],
        child: Scaffold(
          body: BlocConsumer<BottleDetailBloc, BottleDetailState>(
            listenWhen: (previous, current) =>
                previous.deleted != current.deleted ||
                previous.renamedTo != current.renamedTo ||
                (current.error != null && previous.error != current.error),
            listener: (context, state) {
              if (state.deleted) {
                context.read<BottlesBloc>().add(const BottlesEvent.load());
                context.read<LibraryBloc>().add(const LibraryEvent.load());
                RouterManager.go(AppRoute.library, context: context);
              } else if (state.renamedTo case final newName?) {
                context.read<BottlesBloc>().add(const BottlesEvent.load());
                context.read<LibraryBloc>().add(const LibraryEvent.load());
                RouterManager.go(
                  AppRoute.bottleDetail,
                  params: {'name': newName},
                  context: context,
                );
              } else if (state.error case final error?) {
                AppToast.error(context, error.localized(context.l10n));
              }
            },
            builder: (context, state) {
              if (state.isLoading) return const CustomLoading();
              final detail = state.detail;
              if (detail == null) {
                return EmptyState(
                  icon: Icons.wine_bar_rounded,
                  title: context.l10n.bottleDetailOpenFailed,
                  message: state.error?.localized(context.l10n) ?? name,
                  actionLabel: context.l10n.navBackToLibrary,
                  onAction: () =>
                      RouterManager.go(AppRoute.library, context: context),
                );
              }

              // The bottle that is being copied or saved is left alone: renaming
              // or deleting it now would break that.
              final jobs = context.select((BottlesBloc bloc) => bloc.state);
              final busy =
                  state.isBusy ||
                  jobs.duplicating == detail.name ||
                  jobs.exporting == detail.name;
              final column = BottleColumn(
                detail: detail,
                isBusy: busy,
                isOpen: isOpen,
                hints: hints,
                duplicating: jobs.duplicating,
                exporting: jobs.exporting,
                importing: jobs.importing,
              );

              return LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < wideFrom) {
                    return ListView(
                      // KA7: what the page keys scroll.
                      primary: true,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.xxl),
                          child: _center(context, detail, isBusy: busy),
                        ),
                        if (!panelHidden) ...[
                          const SizedBox(height: AppSpacing.xl),
                          _panel(context, column, wide: false),
                        ],
                        const SizedBox(height: AppSpacing.xxl),
                      ],
                    );
                  }

                  final center = SingleChildScrollView(
                    // KA7: what the page keys scroll; the panel keeps its own.
                    primary: true,
                    padding: const EdgeInsets.all(AppSpacing.xxl),
                    child: _center(context, detail, isBusy: busy),
                  );
                  if (panelHidden) return center;
                  return ResizablePanel(
                    part: panelPart,
                    onChanged: (part) => context.read<SectionsBloc>().add(
                      SectionsEvent.resizePanel(part),
                    ),
                    panel: _panel(context, column, wide: true),
                    child: center,
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
