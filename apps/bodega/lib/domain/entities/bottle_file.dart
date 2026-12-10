import 'package:freezed_annotation/freezed_annotation.dart';

part 'bottle_file.freezed.dart';

/// What an entry of a bottle's folder is (BF2): a folder the browser opens, a
/// program, or a link, which it never opens (BF3).
enum BottleFileKind { folder, exe, link }

/// One entry of a bottle's C: drive (BF2).
@freezed
abstract class BottleFile with _$BottleFile {
  const BottleFile._();

  const factory BottleFile({
    required String name,
    required BottleFileKind kind,

    /// Where it is on the computer: what a launch and the add flow take.
    required String path,

    /// As the bottle's programs see it: `C:\Program Files\Game\game.exe`.
    required String windowsPath,

    /// The key it has as an app of its bottle (BF10); empty for what is not a
    /// program.
    @Default('') String key,
  }) = _BottleFile;

  /// The Windows path of the folder it is in, `C:\` at the top.
  String get windowsFolder {
    final end = windowsPath.lastIndexOf(r'\');
    return end <= 2 ? r'C:\' : windowsPath.substring(0, end);
  }
}

/// A folder of a bottle's C: drive, as the disk spells it, and what it holds:
/// folders and links first, then programs (BF2).
@freezed
abstract class BottleFolder with _$BottleFolder {
  const factory BottleFolder({
    required String windowsPath,
    @Default([]) List<BottleFile> entries,
  }) = _BottleFolder;
}

/// The programs a search found, and whether there were more (BF4).
@freezed
abstract class BottleFileSearch with _$BottleFileSearch {
  const factory BottleFileSearch({
    @Default([]) List<BottleFile> files,
    @Default(false) bool capped,

    /// How many it gives at most.
    @Default(200) int limit,
  }) = _BottleFileSearch;
}
