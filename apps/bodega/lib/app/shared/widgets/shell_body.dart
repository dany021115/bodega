import 'package:bodega/app/bloc/bottles/bottles_bloc.dart';
import 'package:bodega/app/bloc/catalog/catalog_bloc.dart';
import 'package:bodega/app/bloc/dependencies/dependencies_bloc.dart';
import 'package:bodega/app/bloc/install/install_bloc.dart';
import 'package:bodega/app/bloc/backends/backends_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/bloc/switch/switch_bloc.dart';
import 'package:bodega/app/bloc/update/update_bloc.dart';
import 'package:bodega/app/presentation/bottles/new_bottle_dialog.dart';
import 'package:bodega/app/router.dart';
import 'package:bodega/app/shared/text/error_text.dart';
import 'package:bodega/app/shared/text/hint_text.dart';
import 'package:bodega/app/shared/text/switch_text.dart';
import 'package:bodega/app/shared/widgets/install_panel.dart';
import 'package:bodega/app/shared/widgets/needs_dialog.dart';
import 'package:bodega/app/shared/widgets/shell_state.dart';
import 'package:bodega/app/shared/widgets/update_dialog.dart';
import 'package:bodega/device/helpers/app_toast.dart';
import 'package:bodega/device/router/manager.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

/// The section, the installation panel, and what the global blocs announce.
class ShellBody extends StatefulWidget {
  final Widget child;

  const ShellBody({super.key, required this.child});

  @override
  State<ShellBody> createState() => _ShellBodyState();
}

/// F-17: where the Mac's menu bar sends Settings, New Bottle and Help
/// (`macos/Runner/AppDelegate.swift`).
const menuChannel = MethodChannel('bodega/menu');

/// Bodega Help: the README, which says what Bodega does and how to start.
final helpPage = Uri.parse('https://github.com/dany021115/bodega#readme');

class _ShellBodyState extends State<ShellBody> {
  Future<void> _onMenu(MethodCall call) async {
    if (call.method == 'fullScreen') {
      fullScreen.value = call.arguments == true;
      return;
    }
    // Over a dialog the menu does nothing, as the dialog is what is asked.
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    switch (call.method) {
      case 'settings':
        RouterManager.go(AppRoute.backends, context: context);
      case 'newBottle':
        await showNewBottleDialog(context);
      case 'help':
        await launchUrl(helpPage);
    }
  }

  @override
  void dispose() {
    menuChannel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    menuChannel.setMethodCallHandler(_onMenu);
    // A3: a check that ended before the shell showed, as on the setup page,
    // opens its dialog now: the listener below sees only what comes after.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = context.read<UpdateBloc>().state;
      if (state.update != null && state.phase == UpdatePhase.available) {
        _showUpdate(context);
      }
    });
  }

  static Future<void> _showUpdate(BuildContext context) =>
      showDialog<void>(context: context, builder: (_) => const UpdateDialog());

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    return MultiBlocListener(
      listeners: [
        // A3: a newer version opens its dialog once per start.
        BlocListener<UpdateBloc, UpdateState>(
          listenWhen: (previous, current) =>
              previous.update == null && current.update != null,
          listener: (context, state) => _showUpdate(context),
        ),
        // MA2: a newer Mach9, once per version, wherever the user is.
        BlocListener<BackendsBloc, BackendsState>(
          listenWhen: (previous, current) =>
              previous.noticeId != current.noticeId,
          listener: (context, state) {
            if (state.mach9Notice case final version?) {
              AppToast.info(
                context,
                context.l10n.engineNewVersion(
                  version,
                  context.l10n.navBackends,
                ),
              );
            }
          },
        ),
        BlocListener<LibraryBloc, LibraryState>(
          listenWhen: (previous, current) =>
              previous.toastId != current.toastId,
          listener: (context, state) {
            if (state.toast case final hint?) {
              AppToast.warning(context, hint.localized(context.l10n));
            }
          },
        ),
        BlocListener<LibraryBloc, LibraryState>(
          listenWhen: (previous, current) =>
              current.error != null && previous.error != current.error,
          listener: (context, state) =>
              AppToast.error(context, state.error!.localized(context.l10n)),
        ),
        // switch-support SA12: what an add found, and a game that ended
        // badly, wherever the user is when it happens.
        BlocListener<SwitchBloc, SwitchState>(
          listenWhen: (previous, current) =>
              previous.noticeId != current.noticeId,
          listener: (context, state) {
            if (state.notice case final notice?) {
              final text = switchNoticeText(context.l10n, notice);
              switch (notice) {
                case SwitchAddedNotice() ||
                    SwitchKeysAddedNotice() ||
                    SwitchFirmwareOpenedNotice():
                  AppToast.success(context, text);
                case SwitchExitedNotice():
                  AppToast.warning(context, text);
              }
            }
          },
        ),
        // The bloc clears its error before each call, so the same failure
        // twice toasts twice.
        BlocListener<SwitchBloc, SwitchState>(
          listenWhen: (previous, current) =>
              current.error != null && previous.error != current.error,
          listener: (context, state) =>
              AppToast.error(context, state.error!.localized(context.l10n)),
        ),
        // A copy of a bottle ends wherever the user is: the page it began on
        // may be gone.
        BlocListener<BottlesBloc, BottlesState>(
          listenWhen: (previous, current) =>
              previous.duplicateId != current.duplicateId,
          listener: (context, state) {
            if (state.duplicated case final copy?) {
              context.read<LibraryBloc>().add(const LibraryEvent.load());
              AppToast.success(context, context.l10n.bottleDuplicated(copy));
            } else if (state.duplicateError case final error?) {
              AppToast.error(context, error.localized(context.l10n));
            }
          },
        ),
        BlocListener<BottlesBloc, BottlesState>(
          listenWhen: (previous, current) =>
              previous.transferId != current.transferId,
          listener: (context, state) {
            final l10n = context.l10n;
            if (state.exported case final done?) {
              AppToast.success(
                context,
                l10n.bottleExported(done.bottle, done.file),
              );
            } else if (state.imported case final name?) {
              context.read<LibraryBloc>().add(const LibraryEvent.load());
              AppToast.success(context, l10n.bottleImported(name));
            } else if (state.transferError case final error?) {
              AppToast.error(context, error.localized(l10n));
            }
          },
        ),
        BlocListener<InstallBloc, InstallState>(
          listenWhen: (previous, current) =>
              previous.phase != current.phase &&
              (current.phase == InstallPhase.done ||
                  current.phase == InstallPhase.idle),
          listener: (context, state) {
            context.read<BottlesBloc>().add(const BottlesEvent.load());
            context.read<CatalogBloc>().add(const CatalogEvent.load());
            context.read<LibraryBloc>().add(const LibraryEvent.load());
            // What the app just installed may need a runtime (DA6).
            if ((state.phase, state.bottle, state.app) case (
              InstallPhase.done,
              final bottle?,
              final app?,
            )) {
              context.read<DependenciesBloc>().add(
                DependenciesEvent.offerCatalogApp(bottle, app.id),
              );
            }
          },
        ),
        // A proposal opens its dialog over whatever page is showing, once.
        BlocListener<DependenciesBloc, DependenciesState>(
          listenWhen: (previous, current) =>
              current.offer != null && previous.offer != current.offer,
          listener: (context, state) async {
            final bloc = context.read<DependenciesBloc>();
            bloc.add(const DependenciesEvent.offerShown());
            await showNeedsDialog(
              context,
              bottle: state.offerBottle!,
              needs: state.offer!,
            );
          },
        ),
        BlocListener<DependenciesBloc, DependenciesState>(
          listenWhen: (previous, current) =>
              current.error != null && previous.error != current.error,
          listener: (context, state) =>
              AppToast.error(context, state.error!.localized(context.l10n)),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: child),
          const InstallPanel(),
        ],
      ),
    );
  }
}
