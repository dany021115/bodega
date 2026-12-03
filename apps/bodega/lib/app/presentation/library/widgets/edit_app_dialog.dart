import 'package:bodega/app/bloc/edit_app/edit_app_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/shared/text/backend_text.dart';
import 'package:bodega/app/shared/text/error_text.dart';
import 'package:bodega/app/shared/widgets/app_icon.dart';
import 'package:bodega/app/shared/widgets/copy_details_button.dart';
import 'package:bodega/app/shared/widgets/custom_loading.dart';
import 'package:bodega/app/shared/widgets/discard_guard.dart';
import 'package:bodega/app/shared/widgets/settings_group.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/di.dart';
import 'package:bodega/domain/entities/library_app.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Name, picture, arguments and variables of [app] (AE7). The library loads
/// again once they are saved, and with it the bottle's page.
Future<void> showEditApp(BuildContext context, LibraryApp app) {
  final library = context.read<LibraryBloc>();
  return showDialog<void>(
    context: context,
    builder: (_) => MultiBlocProvider(
      providers: [
        BlocProvider.value(value: library),
        BlocProvider(
          create: (_) => getIt<EditAppBloc>()..add(EditAppEvent.start(app)),
        ),
      ],
      child: const EditAppDialog(),
    ),
  );
}

class EditAppDialog extends StatefulWidget {
  const EditAppDialog({super.key});

  @override
  State<EditAppDialog> createState() => _EditAppDialogState();
}

class _EditAppDialogState extends State<EditAppDialog> {
  final _title = TextEditingController();
  final _args = TextEditingController();
  final _env = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fill(context.read<EditAppBloc>().state);
  }

  @override
  void dispose() {
    for (final controller in [_title, _args, _env]) {
      controller.dispose();
    }
    super.dispose();
  }

  /// The state's text, when it did not come from the fields themselves.
  void _fill(EditAppState state) {
    if (_title.text != state.title) _title.text = state.title;
    if (_args.text != state.args) _args.text = state.args;
    if (_env.text != state.env) _env.text = state.env;
  }

  /// What the form held before the user's first edit.
  EditAppState? _opened;

  /// The form alone: not a save on its way, nor its error.
  static EditAppState _form(EditAppState state) =>
      state.copyWith(isSaving: false, saved: false, error: null);

  /// KA10. Not while it saves: the dialog closes by itself then.
  bool _dirty(EditAppState state) => switch (_opened) {
    final opened? when !state.isSaving => _form(state) != _form(opened),
    _ => false,
  };

  void _change(EditAppState Function(EditAppState) edit) {
    final bloc = context.read<EditAppBloc>();
    _opened ??= bloc.state;
    bloc.add(EditAppEvent.changed(edit(bloc.state)));
  }

  Future<void> _pick() async {
    final pictures = XTypeGroup(
      label: context.l10n.editAppPictures,
      extensions: const [
        'png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp', 'ico', 'exe', 'EXE', //
      ],
    );
    final file = await openFile(acceptedTypeGroups: [pictures]);
    if (file == null || !mounted) return;
    _change((s) => s.copyWith(icon: file.path, resetIcon: false, error: null));
  }

  /// Without a box of its own: the row is the box.
  InputDecoration _plain(BuildContext context, String? hint) => InputDecoration(
    filled: false,
    isCollapsed: true,
    contentPadding: EdgeInsets.zero,
    hintText: hint,
    // F-26: lighter than a value, so an example never reads as one saved.
    hintStyle: AppTextStyle(context).bodySecondary?.copyWith(
      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.35),
    ),
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);

    return BlocConsumer<EditAppBloc, EditAppState>(
      listener: (context, state) {
        if (state.saved) {
          context.read<LibraryBloc>().add(const LibraryEvent.load());
          Navigator.of(context).pop();
          return;
        }
        _fill(state);
      },
      builder: (context, state) {
        final app = state.app;
        return DiscardGuard(
          dirty: _dirty(state),
          child: AlertDialog(
            title: Text(l10n.editAppTitle),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        AppIcon(
                          id: app?.id ?? '',
                          title: state.title,
                          iconPath:
                              state.icon ??
                              (state.resetIcon ? null : app?.iconPath),
                          size: 64,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              OutlinedButton(
                                onPressed: state.isSaving ? null : _pick,
                                child: Text(l10n.editAppChangePicture),
                              ),
                              if (state.icon != null ||
                                  (app?.customIcon ?? false) &&
                                      !state.resetIcon)
                                TextButton(
                                  onPressed: state.isSaving
                                      ? null
                                      : () => _change(
                                          (s) => s.copyWith(
                                            icon: null,
                                            resetIcon: true,
                                          ),
                                        ),
                                  child: Text(l10n.editAppOwnPicture),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    SettingsGroup(
                      children: [
                        _EditRow(
                          label: l10n.editAppName,
                          child: TextField(
                            key: const ValueKey('edit name'),
                            controller: _title,
                            style: styles.body,
                            textAlign: TextAlign.end,
                            decoration: _plain(context, app?.ownTitle),
                            onChanged: (value) =>
                                _change((s) => s.copyWith(title: value)),
                          ),
                        ),
                        _EditRow(
                          label: l10n.runOptionsArgs,
                          child: TextField(
                            key: const ValueKey('edit args'),
                            controller: _args,
                            style: styles.mono,
                            textAlign: TextAlign.end,
                            decoration: _plain(context, l10n.editAppArgsHint),
                            onChanged: (value) =>
                                _change((s) => s.copyWith(args: value)),
                          ),
                        ),
                        // EA2: the program's fixed backend.
                        if (app != null)
                          _EditRow(
                            label: l10n.editAppBackend,
                            // A narrow dialog shrinks the picker instead of
                            // overflowing it.
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerEnd,
                              child: SettingsPopup<String>(
                                key: ValueKey('edit backend ${state.backend}'),
                                label: l10n.editAppBackend,
                                maxWidth: 140,
                                value: state.backend,
                                items: [
                                  for (final backend in {
                                    'auto',
                                    ...app.backendChoices,
                                    state.backend,
                                  })
                                    (backend, backendLabelText(l10n, backend)),
                                ],
                                onChanged: (backend) => _change(
                                  (s) => s.copyWith(backend: backend),
                                ),
                              ),
                            ),
                          ),
                        // PW3: what Graphics is, under its picker.
                        if (app != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              0,
                              AppSpacing.md,
                              AppSpacing.sm,
                            ),
                            child: Text(
                              l10n.graphicsExplained,
                              style: styles.caption,
                            ),
                          ),
                        if (app != null && app.key.startsWith('steam:'))
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              0,
                              AppSpacing.md,
                              AppSpacing.sm,
                            ),
                            child: Text(
                              l10n.editAppBackendSteamShared,
                              style: styles.caption,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    SettingsGroup(
                      title: l10n.runOptionsEnv,
                      footer: l10n.editAppNote,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          child: TextField(
                            key: const ValueKey('edit env'),
                            controller: _env,
                            minLines: 4,
                            maxLines: 8,
                            style: styles.mono,
                            decoration: _plain(context, l10n.runOptionsEnvHint),
                            onChanged: (value) =>
                                _change((s) => s.copyWith(env: value)),
                          ),
                        ),
                      ],
                    ),
                    if (state.error case final error?) ...[
                      const SizedBox(height: AppSpacing.md),
                      SelectableText(
                        error.localized(l10n),
                        style: styles.body?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      CopyDetailsButton(error: error),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: state.isSaving
                    ? null
                    : () {
                        final bloc = context.read<EditAppBloc>();
                        _opened ??= bloc.state;
                        bloc.add(const EditAppEvent.reset());
                      },
                child: Text(l10n.editAppRestore),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.commonCancel),
              ),
              FilledButton(
                onPressed: state.isSaving
                    ? null
                    : () => context.read<EditAppBloc>().add(
                        const EditAppEvent.submit(),
                      ),
                child: state.isSaving
                    ? const CustomLoading(size: 18)
                    : Text(l10n.commonSave),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A row of the dialog: its label, and its field in the room left.
class _EditRow extends StatelessWidget {
  final String label;
  final Widget child;

  const _EditRow({required this.label, required this.child});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: 11,
    ),
    child: Row(
      children: [
        ExcludeSemantics(child: Text(label, style: AppTextStyle(context).body)),
        const SizedBox(width: AppSpacing.lg),
        Expanded(
          child: Semantics(label: label, child: child),
        ),
      ],
    ),
  );
}
