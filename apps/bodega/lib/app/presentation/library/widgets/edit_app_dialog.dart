import 'package:bodega/app/bloc/edit_app/edit_app_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/shared/text/error_text.dart';
import 'package:bodega/app/shared/widgets/app_icon.dart';
import 'package:bodega/app/shared/widgets/copy_details_button.dart';
import 'package:bodega/app/shared/widgets/custom_loading.dart';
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

  void _change(EditAppState Function(EditAppState) edit) {
    final bloc = context.read<EditAppBloc>();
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
        return AlertDialog(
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
                                (app?.customIcon ?? false) && !state.resetIcon)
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
                  TextField(
                    controller: _title,
                    decoration: InputDecoration(
                      labelText: l10n.editAppName,
                      hintText: app?.ownTitle,
                    ),
                    onChanged: (value) =>
                        _change((s) => s.copyWith(title: value)),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _args,
                    decoration: InputDecoration(labelText: l10n.runOptionsArgs),
                    onChanged: (value) =>
                        _change((s) => s.copyWith(args: value)),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _env,
                    minLines: 3,
                    maxLines: 8,
                    style: styles.mono,
                    decoration: InputDecoration(
                      labelText: l10n.runOptionsEnv,
                      hintText: l10n.runOptionsEnvHint,
                    ),
                    onChanged: (value) =>
                        _change((s) => s.copyWith(env: value)),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(l10n.editAppNote, style: styles.caption),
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
                  : () => context.read<EditAppBloc>().add(
                      const EditAppEvent.reset(),
                    ),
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
        );
      },
    );
  }
}
