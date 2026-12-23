import 'package:bodega/app/bloc/lan/lan_bloc.dart';
import 'package:bodega/app/shared/text/error_text.dart';
import 'package:bodega/app/shared/widgets/confirm_dialog.dart';
import 'package:bodega/app/shared/widgets/settings_group.dart';
import 'package:bodega/device/helpers/app_toast.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/domain/entities/lan_room.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

/// The website's downloads, where Windows gets Bodega again (WR7).
final downloadPage = Uri.parse('https://dany021115.github.io/bodega/#download');

/// Play with friends: rooms for LAN games across networks (LN9).
class LanPage extends StatefulWidget {
  /// Below the page, in its list: Windows' settings (windows-rooms WR7).
  final Widget? footer;

  const LanPage({super.key, this.footer});

  @override
  State<LanPage> createState() => _LanPageState();
}

class _LanPageState extends State<LanPage> {
  final _name = TextEditingController();
  final _code = TextEditingController();

  @override
  void initState() {
    super.initState();
    final lan = context.read<LanBloc>();
    _name.text = lan.state.name;
    lan.add(const LanEvent.check());
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      body: BlocConsumer<LanBloc, LanRoomState>(
        // The remembered name, once the first check reads it.
        listenWhen: (before, now) => before.name != now.name,
        listener: (context, state) {
          if (_name.text.isEmpty) _name.text = state.name;
        },
        builder: (context, state) => ListView(
          primary: true,
          padding: const EdgeInsets.all(AppSpacing.xxl),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l10n.navLan, style: styles.screenTitle),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      state.reinstall ? l10n.lanIntroWindows : l10n.lanIntro,
                      style: styles.body,
                    ),
                    if (_problem(context, state) case final problem?) ...[
                      const SizedBox(height: AppSpacing.md),
                      SelectableText(
                        problem,
                        style: styles.body?.copyWith(color: colors.error),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    ..._body(context, state),
                    if (widget.footer case final footer?) ...[
                      const SizedBox(height: AppSpacing.xxl),
                      footer,
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// What went wrong last, in plain words.
  String? _problem(BuildContext context, LanRoomState state) {
    final l10n = context.l10n;
    if (state.failure case final failure?) return failure.localized(l10n);
    if (state.installFailed) return l10n.lanInstallFailed;
    return switch (state.error) {
      null => null,
      LanError.notInstalled => l10n.lanErrorNotInstalled,
      LanError.busy => l10n.lanErrorBusy,
      LanError.badCode => l10n.lanErrorBadCode,
      LanError.wrongCode => l10n.lanErrorWrongCode,
      LanError.full => l10n.lanErrorFull,
      LanError.closed => l10n.lanErrorClosed,
      LanError.relay => l10n.lanErrorRelay,
      LanError.overlap => l10n.lanErrorOverlap,
      LanError.connect => l10n.lanErrorConnect,
      LanError.lost => l10n.lanErrorLost,
      LanError.other => l10n.lanErrorOther(state.detail ?? '?'),
    };
  }

  List<Widget> _body(BuildContext context, LanRoomState state) {
    if (!state.checked) {
      return const [Center(child: CircularProgressIndicator())];
    }
    if (state.phase != LanPhase.none) return _room(context, state);
    if (!state.installed) return _install(context, state);
    return _start(context, state);
  }

  List<Widget> _install(BuildContext context, LanRoomState state) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);
    final lan = context.read<LanBloc>();
    final manual = state.manualInstall;
    if (state.reinstall) {
      return [
        SettingsGroup(
          children: [
            SettingsRow(
              title: l10n.lanReinstallBody,
              trailing: FilledButton(
                onPressed: () => launchUrl(downloadPage),
                child: Text(l10n.lanReinstallButton),
              ),
            ),
          ],
        ),
      ];
    }
    return [
      SettingsGroup(
        title: l10n.lanInstallTitle,
        children: [
          SettingsRow(
            title: l10n.lanInstallBody,
            trailing: manual != null
                ? null
                : FilledButton(
                    onPressed: state.busy
                        ? null
                        : () => lan.add(const LanEvent.install()),
                    child: Text(l10n.lanInstall),
                  ),
          ),
          if (manual != null)
            SettingsRow(
              title: l10n.lanManualInstall,
              below: [
                const SizedBox(height: AppSpacing.sm),
                SelectableText(manual, style: styles.mono),
                const SizedBox(height: AppSpacing.sm),
              ],
              trailing: TextButton(
                onPressed: () => lan.add(const LanEvent.check()),
                child: Text(l10n.lanCheckAgain),
              ),
            ),
        ],
      ),
    ];
  }

  List<Widget> _start(BuildContext context, LanRoomState state) {
    final l10n = context.l10n;
    final lan = context.read<LanBloc>();
    String name() => _name.text.trim();
    return [
      SettingsGroup(
        children: [
          SettingsRow(
            title: l10n.lanYourName,
            trailing: SizedBox(
              width: 240,
              child: TextField(
                controller: _name,
                maxLength: 32,
                decoration: const InputDecoration(
                  isDense: true,
                  counterText: '',
                ),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.xl),
      SettingsGroup(
        title: l10n.lanOpenTitle,
        children: [
          SettingsRow(
            title: l10n.lanOpenNote,
            trailing: FilledButton(
              onPressed: () => lan.add(LanEvent.open(name())),
              child: Text(l10n.lanOpen),
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.xl),
      SettingsGroup(
        title: l10n.lanJoinTitle,
        children: [
          SettingsRow(
            title: l10n.lanCode,
            below: [
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _code,
                      decoration: const InputDecoration(isDense: true),
                      onSubmitted: (_) => _join(lan, name()),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  FilledButton(
                    onPressed: () => _join(lan, name()),
                    child: Text(l10n.lanJoin),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
          ),
        ],
      ),
      // On Windows, Bodega's uninstaller removes it (WR2).
      if (!state.reinstall) ...[
        const SizedBox(height: AppSpacing.xl),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: state.busy
                ? null
                : () => lan.add(const LanEvent.uninstall()),
            child: Text(l10n.lanUninstall),
          ),
        ),
      ],
    ];
  }

  void _join(LanBloc lan, String name) {
    final code = _code.text.trim();
    if (code.isNotEmpty) lan.add(LanEvent.join(code, name));
  }

  List<Widget> _room(BuildContext context, LanRoomState state) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);
    final lan = context.read<LanBloc>();
    final room = state.room;
    final entering =
        state.phase == LanPhase.opening || state.phase == LanPhase.joining;
    if (entering && room?.address == null) {
      return [
        Row(
          children: [
            const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: AppSpacing.md),
            Text(
              state.phase == LanPhase.opening
                  ? l10n.lanOpening
                  : l10n.lanJoining,
              style: styles.body,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: () => lan.add(const LanEvent.leave()),
            child: Text(l10n.commonCancel),
          ),
        ),
      ];
    }
    final creator = state.phase == LanPhase.open;
    return [
      if (room?.code case final code? when creator) ...[
        SettingsGroup(
          title: l10n.lanCode,
          footer: l10n.lanCodeNote,
          children: [
            SettingsRow(
              title: code,
              trailing: TextButton.icon(
                icon: const Icon(Icons.copy_rounded),
                label: Text(l10n.lanCopyCode),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: code));
                  if (context.mounted) {
                    AppToast.success(context, l10n.commonCopied);
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
      ],
      SettingsGroup(
        title: l10n.lanPlayers,
        footer: room?.address == null ? null : l10n.lanAddress(room!.address!),
        children: [
          for (final player in room?.players ?? const <LanPlayer>[])
            SettingsRow(
              leading: Icon(
                player.path == LanPath.host
                    ? Icons.home_rounded
                    : Icons.person_rounded,
              ),
              title: player.name,
              notes: [
                switch (player.path) {
                  LanPath.host => l10n.lanPathHost,
                  LanPath.direct => l10n.lanPathDirect,
                  LanPath.relay => l10n.lanPathRelay,
                  LanPath.unknown => l10n.lanPathUnknown,
                },
              ],
              trailing: SelectableText(player.address, style: styles.body),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.xl),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: FilledButton.tonal(
          onPressed: () async {
            if (creator &&
                !await confirm(
                  context,
                  title: l10n.lanCloseTitle,
                  message: l10n.lanCloseMessage,
                  action: l10n.lanClose,
                )) {
              return;
            }
            lan.add(const LanEvent.leave());
          },
          child: Text(l10n.lanLeave),
        ),
      ),
    ];
  }
}
