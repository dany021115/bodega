import 'package:bodega/app/bloc/bottle_files/bottle_files_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/presentation/bottle_files/widgets/bottle_file_row.dart';
import 'package:bodega/app/presentation/bottle_files/widgets/bottle_path_bar.dart';
import 'package:bodega/app/shared/text/error_text.dart';
import 'package:bodega/app/shared/widgets/app_search_field.dart';
import 'package:bodega/app/shared/widgets/copy_details_button.dart';
import 'package:bodega/app/shared/widgets/custom_loading.dart';
import 'package:bodega/app/shared/widgets/gradient_button.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/di.dart';
import 'package:bodega/domain/entities/bottle_file.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Where the browser was opened from, which decides what a program offers.
enum BottleFilesMode {
  /// The bottle's panel: "Add to bottle" and "Open" (BF9).
  browse,

  /// The add-app dialog: "Choose" (BF11).
  pick,
}

/// The browser of [bottle]'s C: drive (BF7). Returns the program to add
/// ([BottleFilesMode.browse]) or the one chosen ([BottleFilesMode.pick]), or
/// null.
Future<BottleFile?> showBottleFilesDialog(
  BuildContext context, {
  required String bottle,
  BottleFilesMode mode = BottleFilesMode.browse,
}) => showDialog<BottleFile>(
  context: context,
  builder: (_) => BlocProvider(
    create: (_) => getIt<BottleFilesBloc>()..add(BottleFilesEvent.load(bottle)),
    child: BottleFilesDialog(mode: mode),
  ),
);

class BottleFilesDialog extends StatelessWidget {
  final BottleFilesMode mode;

  const BottleFilesDialog({super.key, this.mode = BottleFilesMode.browse});

  /// Runs [file] once, as "Run .exe" does (BF9).
  void _run(BuildContext context, BottleFile file) {
    final bottle = context.read<BottleFilesBloc>().state.bottle;
    context.read<LibraryBloc>().add(LibraryEvent.run(bottle, file.path));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);
    final bloc = context.read<BottleFilesBloc>();

    return BlocBuilder<BottleFilesBloc, BottleFilesState>(
      builder: (context, state) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760, maxHeight: 640),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(context, state, styles),
                const SizedBox(height: AppSpacing.md),
                BottlePathBar(
                  crumbs: state.crumbs,
                  onOpen: (path) => bloc.add(BottleFilesEvent.open(path)),
                  onUp: state.parent == null
                      ? null
                      : () => bloc.add(const BottleFilesEvent.up()),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppSearchField(
                  // A new folder starts with an empty field, as its list
                  // shows no search.
                  key: ValueKey(state.folder),
                  hint: l10n.bottleFilesSearchHint,
                  // Emptied, by hand or with its button, it ends the search.
                  onChanged: (text) {
                    if (text.isEmpty) {
                      bloc.add(const BottleFilesEvent.search(''));
                    }
                  },
                  onSubmitted: (text) =>
                      bloc.add(BottleFilesEvent.search(text)),
                ),
                const SizedBox(height: AppSpacing.md),
                Expanded(child: _body(context, state)),
                const SizedBox(height: AppSpacing.md),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      mode == BottleFilesMode.pick
                          ? l10n.commonCancel
                          : l10n.commonClose,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(
    BuildContext context,
    BottleFilesState state,
    AppTextStyle styles,
  ) {
    final l10n = context.l10n;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.bottleFilesTitle(state.bottle),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: styles.sectionTitle,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                mode == BottleFilesMode.pick
                    ? l10n.bottleFilesPickSubtitle
                    : l10n.bottleFilesSubtitle,
                style: styles.caption,
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: l10n.commonClose,
          // KA2: the tooltip is not the name on macOS.
          icon: Icon(Icons.close_rounded, semanticLabel: l10n.commonClose),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _body(BuildContext context, BottleFilesState state) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);

    if (state.isLoading || state.isSearching) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CustomLoading(),
            if (state.isSearching) ...[
              const SizedBox(height: AppSpacing.sm),
              Semantics(
                liveRegion: true,
                child: Text(l10n.bottleFilesSearching, style: styles.caption),
              ),
            ],
          ],
        ),
      );
    }

    final results = state.results;
    final files = results?.files ?? state.entries;
    final notes = <Widget>[
      if (state.error case final error?) ...[
        SelectableText(
          error.localized(l10n),
          style: styles.body?.copyWith(
            color: Theme.of(context).colorScheme.error,
          ),
        ),
        CopyDetailsButton(error: error),
        const SizedBox(height: AppSpacing.sm),
      ] else if (files.isEmpty)
        Text(
          results == null
              ? l10n.bottleFilesEmpty
              : l10n.bottleFilesNoResults(state.folder, state.query),
          style: styles.bodySecondary,
        ),
      if (results != null && results.capped)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Text(
            l10n.bottleFilesCapped(results.limit),
            style: styles.caption,
          ),
        ),
    ];

    return ListView.builder(
      itemCount: notes.length + files.length,
      itemBuilder: (context, index) => index < notes.length
          ? notes[index]
          : _row(context, state, files[index - notes.length], results != null),
    );
  }

  Widget _row(
    BuildContext context,
    BottleFilesState state,
    BottleFile file,
    bool found,
  ) {
    final l10n = context.l10n;
    final inBottle = state.inBottle(file);
    void take() => Navigator.of(context).pop(file);

    return switch (file.kind) {
      BottleFileKind.folder => BottleFileRow(
        file: file,
        onTap: () => context.read<BottleFilesBloc>().add(
          BottleFilesEvent.open(file.windowsPath),
        ),
      ),
      BottleFileKind.link => BottleFileRow(
        file: file,
        note: l10n.bottleFilesLinkNote,
      ),
      BottleFileKind.exe => BottleFileRow(
        file: file,
        // A search's results come from many folders.
        note: found ? file.windowsFolder : null,
        tag: inBottle ? l10n.bottleFilesInBottle : null,
        actions: switch (mode) {
          BottleFilesMode.browse => [
            TextButton(
              onPressed: () => _run(context, file),
              child: Text(l10n.commonOpen),
            ),
            GradientButton(
              label: l10n.bottleFilesAdd,
              onPressed: inBottle ? null : take,
            ),
          ],
          // BF11: the add flow says when it is already there.
          BottleFilesMode.pick => [
            GradientButton(label: l10n.bottleFilesChoose, onPressed: take),
          ],
        },
      ),
    };
  }
}
