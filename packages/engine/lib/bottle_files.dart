part of 'engine.dart';

/// What an entry of a bottle's folder is (BF2): a folder the browser opens, a
/// program, or a link, which nothing here follows.
enum BottleFileKind { folder, exe, link }

/// One entry of a bottle's C: drive (BF2): its [name], its [path] on this
/// computer, which a launch takes, and its [windowsPath], `C:\…`, as the
/// programs in the bottle see it.
typedef BottleFile = ({
  String name,
  BottleFileKind kind,
  String path,
  String windowsPath,
});

/// A folder of a bottle's C: drive as the disk spells it, and what it holds.
typedef BottleFolder = ({String windowsPath, List<BottleFile> entries});

/// The programs a search found, and whether more than [bottleFilesLimit]
/// matched (BF4).
typedef BottleFileSearch = ({List<BottleFile> files, bool capped});

/// How many programs a search gives at most (BF4).
const bottleFilesLimit = 200;

/// The folder names of [windowsPath] under `C:\`, or null when it is not a
/// folder of C: (BF1): another drive, a share, a relative path or one with
/// `..`. `C:`, `c:/`, `C:\` and an empty path are all `C:\`.
List<String>? _cSegments(String windowsPath) {
  final path = windowsPath.trim().replaceAll('/', r'\');
  if (path.isEmpty) return const [];
  if (!RegExp(r'^[cC]:(\\|$)').hasMatch(path)) return null;
  final segments = [
    for (final segment in path.substring(2).split(r'\'))
      if (segment.isNotEmpty && segment != '.') segment,
  ];
  return segments.contains('..') ? null : segments;
}

/// `C:\` followed by [names], joined as Windows does.
String _cPath(List<String> names) => 'C:\\${names.join(r'\')}';

String _baseName(String path) => path.split('/').last;

/// The folder [windowsPath] names in [drive], `drive_c`, walked one name at a
/// time against what each folder holds, ignoring case (BF1). Unlike
/// [findCI], no step goes through a link, not even in the middle: a link on
/// the way is [UnexpectedLink]; a name that is missing, a file or outside C:
/// is [MissingFile].
({String path, String windowsPath}) _cFolder(String drive, String windowsPath) {
  final segments = _cSegments(windowsPath);
  if (segments == null) throw MissingFile(windowsPath);
  var current = drive;
  final names = <String>[];
  for (final segment in segments) {
    final children = Directory(current).listSync(followLinks: false);
    // The exact name first: a disk that keeps case may hold both.
    final match =
        children.where((e) => _baseName(e.path) == segment).firstOrNull ??
        children
            .where(
              (e) => _baseName(e.path).toLowerCase() == segment.toLowerCase(),
            )
            .firstOrNull;
    if (match == null) throw MissingFile(windowsPath);
    names.add(_baseName(match.path));
    if (match is Link) throw UnexpectedLink(_cPath(names));
    if (match is! Directory) throw MissingFile(windowsPath);
    current = match.path;
  }
  return (path: current, windowsPath: _cPath(names));
}

/// [bottle]'s `drive_c`, which must be a real folder: a bottle without one
/// is [BottleNotReady].
String _driveOf(String home, String bottle) {
  final drive = '${_existing(home, bottle)}/prefix/drive_c';
  if (!_isRealDirectory(drive)) throw BottleNotReady(bottle);
  return drive;
}

/// [entity] as an entry of the folder whose Windows path is [windowsFolder],
/// or null when the browser does not show it: files that are not programs.
BottleFile? _entryOf(FileSystemEntity entity, String windowsFolder) {
  final name = _baseName(entity.path);
  final kind = switch (entity) {
    Link() => BottleFileKind.link,
    Directory() => BottleFileKind.folder,
    File() when name.toLowerCase().endsWith('.exe') => BottleFileKind.exe,
    _ => null,
  };
  if (kind == null) return null;
  final separator = windowsFolder.endsWith(r'\') ? '' : r'\';
  return (
    name: name,
    kind: kind,
    path: entity.path,
    windowsPath: '$windowsFolder$separator$name',
  );
}

/// Names ignoring case, then as they are, so the order never depends on the
/// disk.
int _byName(String a, String b) {
  final folded = a.toLowerCase().compareTo(b.toLowerCase());
  return folded != 0 ? folded : a.compareTo(b);
}

/// The folder [windowsPath] of [bottle]'s C: drive (BF1, BF2): its folders
/// and links first, then its programs, each by name. Other files are left
/// out, and nothing is followed: a link is listed, never opened. `dosdevices`
/// is outside C: and never reached.
BottleFolder bottleFolder(
  String home,
  String bottle, [
  String windowsPath = r'C:\',
]) {
  final folder = _cFolder(_driveOf(home, bottle), windowsPath);
  final entries = [
    for (final entity in Directory(folder.path).listSync(followLinks: false))
      ?_entryOf(entity, folder.windowsPath),
  ];
  int group(BottleFile file) => file.kind == BottleFileKind.exe ? 1 : 0;
  entries.sort((a, b) {
    final byGroup = group(a) - group(b);
    return byGroup != 0 ? byGroup : _byName(a.name, b.name);
  });
  return (windowsPath: folder.windowsPath, entries: entries);
}

/// The programs under the folder [windowsPath] of [bottle]'s C: drive whose
/// name holds [text], ignoring case (BF4): the nearest first, then by name.
/// It never goes through a link, skips a folder it cannot read, and stops at
/// [limit], with `capped` when there were more. From `C:\`, `C:\windows` is
/// left out: it holds Wine's own programs, and is searched only from inside.
BottleFileSearch findBottleExes(
  String home,
  String bottle,
  String text, {
  String windowsPath = r'C:\',
  int limit = bottleFilesLimit,
}) {
  final start = _cFolder(_driveOf(home, bottle), windowsPath);
  final wanted = text.trim().toLowerCase();
  final found = <BottleFile>[];
  // Breadth first: what is nearer the folder comes first.
  final queue = [(path: start.path, windowsPath: start.windowsPath)];
  for (var i = 0; i < queue.length; i++) {
    final folder = queue[i];
    final List<FileSystemEntity> children;
    try {
      children = Directory(folder.path).listSync(followLinks: false)
        ..sort((a, b) => _byName(_baseName(a.path), _baseName(b.path)));
    } on FileSystemException {
      continue;
    }
    for (final entity in children) {
      final entry = _entryOf(entity, folder.windowsPath);
      switch (entry?.kind) {
        case BottleFileKind.exe when entry!.name.toLowerCase().contains(wanted):
          if (found.length == limit) return (files: found, capped: true);
          found.add(entry);
        case BottleFileKind.folder
            when !(i == 0 &&
                start.windowsPath == r'C:\' &&
                entry!.name.toLowerCase() == 'windows'):
          queue.add((path: entity.path, windowsPath: entry!.windowsPath));
        case _:
          break;
      }
    }
  }
  return (files: found, capped: false);
}

/// `bodega files <bottle> [--find <text>] [windows-path]` (BF5): the work of
/// the verb, which writes to [out] and gives the exit code, or null for a bad
/// usage.
Future<int> Function(String home)? filesVerb(
  List<String> args,
  StringSink out,
) {
  final parsed = switch (args) {
    [final bottle] => (bottle: bottle, find: null, path: r'C:\'),
    [final bottle, final path] when !path.startsWith('--') => (
      bottle: bottle,
      find: null,
      path: path,
    ),
    [final bottle, '--find', final text] => (
      bottle: bottle,
      find: text,
      path: r'C:\',
    ),
    [final bottle, '--find', final text, final path] => (
      bottle: bottle,
      find: text,
      path: path,
    ),
    _ => null,
  };
  if (parsed == null || parsed.bottle.startsWith('--')) return null;
  final (:bottle, :find, :path) = parsed;
  return (home) async {
    if (find == null) {
      final folder = bottleFolder(home, bottle, path);
      out.writeln(folder.windowsPath);
      for (final entry in folder.entries) {
        out.writeln('  ${entry.kind.name.padRight(6)}  ${entry.name}');
      }
      return 0;
    }
    final search = findBottleExes(home, bottle, find, windowsPath: path);
    for (final file in search.files) {
      out.writeln(file.windowsPath);
    }
    if (search.capped) {
      out.writeln(
        'only the first $bottleFilesLimit are shown: search for more of the '
        'name',
      );
    }
    return 0;
  };
}
