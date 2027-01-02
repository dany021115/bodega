import 'package:bodega/app/bloc/android/android_bloc.dart';
import 'package:bodega/app/bloc/bottles/bottles_bloc.dart';
import 'package:bodega/app/bloc/dependencies/dependencies_bloc.dart';
import 'package:bodega/app/bloc/setup/setup_bloc.dart';
import 'package:bodega/app/presentation/add_app/add_app_dialog.dart';
import 'package:bodega/app/router.dart';
import 'package:bodega/device/helpers/app_toast.dart';
import 'package:bodega/device/router/manager.dart';
import 'package:bodega/device/theme/radius.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/domain/entities/android_status.dart';
import 'package:bodega/domain/entities/bottle.dart';
import 'package:bodega/domain/entities/runtime_kind.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// A Windows program dropped anywhere on the window goes to the add-app dialog
/// of a bottle, chosen as an installer (DP1).
class ProgramDrop extends StatefulWidget {
  final Widget child;

  const ProgramDrop({super.key, required this.child});

  @override
  State<ProgramDrop> createState() => _ProgramDropState();
}

class _ProgramDropState extends State<ProgramDrop> {
  bool _dragging = false;

  /// Over a dialog a drop does nothing, as the dialog is what is asked.
  bool get _free => ModalRoute.of(context)?.isCurrent ?? true;

  Future<void> _dropped(List<DropItem> items) async {
    if (!_free) return;
    final l10n = context.l10n;
    final androidApps = [
      for (final item in items)
        if (item is! DropItemDirectory && isAndroidFile(item.path)) item.path,
    ];
    if (androidApps.isNotEmpty &&
        context.read<SetupBloc>().state.capabilities.androidGames) {
      // AN5. The page tells how it goes, or that Android is not installed.
      context.read<AndroidBloc>().add(AndroidEvent.addApps(androidApps));
      return RouterManager.go(AppRoute.android, context: context);
    }
    final programs = items.where(
      (item) =>
          item is! DropItemDirectory &&
          item.path.toLowerCase().endsWith('.exe'),
    );
    if (programs.isEmpty) {
      return AppToast.warning(context, l10n.dropNotAProgram);
    }
    final exe = programs.first.path;
    final bottles = [
      for (final bottle in context.read<BottlesBloc>().state.bottles)
        if (bottle.ready) bottle,
    ];
    if (bottles.isEmpty) return AppToast.warning(context, l10n.dropNoBottle);
    final bottle = bottles.length == 1
        ? bottles.single
        : await _askBottle(exe.split('/').last, bottles);
    if (bottle == null || !mounted) return;
    final key = await showAddAppDialog(
      context,
      bottle: bottle.name,
      native: bottle.runtime == RuntimeKind.mach9,
      exe: exe,
      installer: true,
    );
    if (key != null && mounted) {
      context.read<DependenciesBloc>().add(
        DependenciesEvent.offer(bottle.name, key),
      );
    }
  }

  Future<Bottle?> _askBottle(String program, List<Bottle> bottles) =>
      showDialog<Bottle>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(context.l10n.dropChooseBottle(program)),
          children: [
            for (final bottle in bottles)
              // SimpleDialogOption alone has no role: macOS shows it as text.
              Semantics(
                button: true,
                container: true,
                child: SimpleDialogOption(
                  onPressed: () => Navigator.of(context).pop(bottle),
                  child: Text(bottle.name),
                ),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: AppSpacing.lg),
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(context.l10n.commonCancel),
                ),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DropTarget(
      onDragEntered: (_) {
        if (_free) setState(() => _dragging = true);
      },
      onDragExited: (_) => setState(() => _dragging = false),
      onDragDone: (details) => _dropped(details.files),
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (_dragging)
            IgnorePointer(
              child: ColoredBox(
                color: colors.scrim.withValues(alpha: 0.6),
                child: Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHigh,
                      borderRadius: AppRadius.mdBorder,
                      border: Border.all(color: colors.primary, width: 2),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xxl),
                      child: Text(
                        context.l10n.dropHint,
                        style: AppTextStyle(context).sectionTitle,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
