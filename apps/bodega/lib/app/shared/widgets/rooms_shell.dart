import 'package:bodega/app/bloc/update/update_bloc.dart';
import 'package:bodega/app/presentation/backends/widgets/general_settings.dart';
import 'package:bodega/app/presentation/lan/lan_page.dart';
import 'package:bodega/app/shared/widgets/update_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Windows' whole window (windows-rooms WR7): the rooms page, and below it
/// the appearance, the language and updates. A newer version opens its
/// dialog, as in the main shell (A3).
class RoomsShell extends StatefulWidget {
  const RoomsShell({super.key});

  @override
  State<RoomsShell> createState() => _RoomsShellState();
}

class _RoomsShellState extends State<RoomsShell> {
  @override
  void initState() {
    super.initState();
    // A check that ended before the window showed opens its dialog now.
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
    return BlocListener<UpdateBloc, UpdateState>(
      listenWhen: (previous, current) =>
          previous.update == null && current.update != null,
      listener: (context, state) => _showUpdate(context),
      child: const LanPage(footer: GeneralSettings()),
    );
  }
}
