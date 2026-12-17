import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/bloc/ports/ports_bloc.dart';
import 'package:bodega/app/presentation/library/widgets/port_row.dart';
import 'package:bodega/app/shared/text/error_text.dart';
import 'package:bodega/app/shared/widgets/copy_details_button.dart';
import 'package:bodega/app/shared/widgets/custom_loading.dart';
import 'package:bodega/app/shared/widgets/empty_state.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/di.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/bottle_ports.dart';
import 'package:bodega/domain/entities/library_app.dart';
import 'package:bodega/domain/entities/port_socket.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The network ports of [app]'s bottle while it runs (AP9–AP12). Its bloc
/// reads them every 2 s and closes with the dialog, which ends the reads.
Future<void> showPorts(BuildContext context, LibraryApp app) {
  final library = context.read<LibraryBloc>();
  return showDialog<void>(
    context: context,
    builder: (_) => MultiBlocProvider(
      providers: [
        BlocProvider.value(value: library),
        BlocProvider(
          create: (_) =>
              getIt<PortsBloc>()..add(PortsEvent.start(app.bottle, app.exe)),
        ),
      ],
      child: PortsDialog(app: app),
    ),
  );
}

class PortsDialog extends StatefulWidget {
  final LibraryApp app;

  const PortsDialog({super.key, required this.app});

  @override
  State<PortsDialog> createState() => _PortsDialogState();
}

class _PortsDialogState extends State<PortsDialog> {
  /// Whether the library has the app running (AP8, AP12).
  bool _running(LibraryState state) =>
      state.running[widget.app.bottle]?.contains(widget.app.key) ?? false;

  @override
  void initState() {
    super.initState();
    if (!_running(context.read<LibraryBloc>().state)) {
      context.read<PortsBloc>().add(const PortsEvent.stop());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final app = widget.app;
    final running = context.select((LibraryBloc bloc) => _running(bloc.state));

    return BlocListener<LibraryBloc, LibraryState>(
      listenWhen: (previous, current) =>
          _running(previous) && !_running(current),
      listener: (context, _) =>
          context.read<PortsBloc>().add(const PortsEvent.stop()),
      child: AlertDialog(
        title: Text(
          l10n.portsTitle(app.title),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        content: SizedBox(
          width: 560,
          child: running
              ? BlocBuilder<PortsBloc, PortsState>(builder: _body)
              : Semantics(
                  liveRegion: true,
                  child: EmptyState(
                    icon: Icons.power_settings_new_rounded,
                    title: l10n.portsNotRunningTitle(app.title),
                    message: l10n.portsNotRunningMessage,
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonClose),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, PortsState state) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);
    final ports = state.ports;
    if (ports == null) {
      if (state.error case final error?) return _error(context, error);
      return const SizedBox(height: 160, child: CustomLoading());
    }
    final processes = state.processes;
    final lan = [for (final address in ports.lan) address.address];
    final serverHolds = processes.any((p) => p.server && p.sockets.isNotEmpty);

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _lan(context, ports.lan),
          const Divider(height: AppSpacing.xxl),
          if (state.error case final error?) ...[
            _error(context, error),
            const SizedBox(height: AppSpacing.md),
          ],
          if (processes.isEmpty)
            EmptyState(
              icon: Icons.lan_outlined,
              title: l10n.portsNoneTitle,
              message: l10n.portsNoneMessage(
                widget.app.title,
                widget.app.bottle,
              ),
            ),
          for (final process in processes) ...[
            Text(
              l10n.portsProcess(process.name, process.pid),
              style: styles.subsectionTitle,
            ),
            const SizedBox(height: AppSpacing.xs),
            if (process.server)
              Text(l10n.portsServerHint, style: styles.caption),
            // On the Native engine the server often holds the app's sockets.
            if (process.sockets.isEmpty)
              Text(
                serverHolds
                    ? l10n.portsProcessNoneServer
                    : l10n.portsProcessNone,
                style: styles.bodySecondary,
              ),
            ..._section(context, l10n.portsListening, [
              for (final s in process.sockets)
                if (s.open) s,
            ], lan),
            ..._section(context, l10n.portsConnections, [
              for (final s in process.sockets)
                if (!s.open) s,
            ], lan),
            const SizedBox(height: AppSpacing.lg),
          ],
        ],
      ),
    );
  }

  /// This computer's LAN addresses, for friends (AP11), the room's named so
  /// (LN10).
  Widget _lan(BuildContext context, List<LanAddress> lan) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.portsLanTitle, style: styles.label),
        const SizedBox(height: AppSpacing.xs),
        if (lan.isEmpty)
          Text(l10n.portsNoLan, style: styles.bodySecondary)
        else ...[
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.xs,
            children: [
              for (final address in lan)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SelectableText(address.address, style: styles.body),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      address.room ? l10n.portsBodegaRoom : address.name,
                      style: styles.caption,
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(l10n.portsLanHint, style: styles.caption),
        ],
      ],
    );
  }

  List<Widget> _section(
    BuildContext context,
    String title,
    List<PortSocket> sockets,
    List<String> lan,
  ) {
    if (sockets.isEmpty) return const [];
    return [
      const SizedBox(height: AppSpacing.xs),
      Text(title, style: AppTextStyle(context).label),
      for (final socket in sockets) PortRow(socket: socket, lan: lan),
    ];
  }

  Widget _error(BuildContext context, AppError error) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      SelectableText(
        error.localized(context.l10n),
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
      CopyDetailsButton(error: error),
    ],
  );
}
