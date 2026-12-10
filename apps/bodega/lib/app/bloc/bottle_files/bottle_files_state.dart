part of 'bottle_files_bloc.dart';

@freezed
abstract class BottleFilesState with _$BottleFilesState {
  const BottleFilesState._();

  const factory BottleFilesState({
    @Default('') String bottle,

    /// The folder shown, as the disk spells it.
    @Default(r'C:\') String folder,
    @Default([]) List<BottleFile> entries,
    @Default(true) bool isLoading,

    /// The text searched for; empty while the folder is shown.
    @Default('') String query,

    /// What the search found; null while the folder is shown.
    BottleFileSearch? results,
    @Default(false) bool isSearching,

    /// The keys of the bottle's apps (BF10).
    @Default({}) Set<String> appKeys,
    AppError? error,
  }) = _BottleFilesState;

  /// The folders of the breadcrumb, from `C:\` to [folder].
  List<String> get crumbs {
    final names = folder.substring(3).split(r'\').where((n) => n.isNotEmpty);
    return [
      r'C:\',
      for (final (index, _) in names.indexed)
        'C:\\${names.take(index + 1).join(r'\')}',
    ];
  }

  /// The folder above [folder], or null at `C:\`.
  String? get parent {
    final all = crumbs;
    return all.length < 2 ? null : all[all.length - 2];
  }

  /// Whether [file] is already one of the bottle's apps (BF10).
  bool inBottle(BottleFile file) =>
      file.key.isNotEmpty && appKeys.contains(file.key);
}
