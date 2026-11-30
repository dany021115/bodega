part of 'engine.dart';

/// The letters a volume may get (VD2): before `z:`, so that installers which
/// take the first drive that is not the system's find a writable one, and past
/// the first ones, which Wine's mount manager gives to discs.
const _volumeLetters = 's t u v w x y';

/// VD2–VD6: gives the external volume that holds [exe] a drive of its own in
/// the bottle [dir], before its session boots. Returns the log header's lines.
Future<List<String>> _syncVolumeDrive(String rt, String dir, String exe) async {
  try {
    final volume = hostPlatform.externalVolume(exe);
    final drives = '$dir/prefix/dosdevices';
    if (volume == null || !_isRealDirectory(drives)) return const [];
    // Never through a link: `z:` is `/`, and these are whole disks.
    final entries = {
      for (final entry in Directory(drives).listSync(followLinks: false))
        entry.path.split('/').last.toLowerCase(): entry,
    };
    for (final MapEntry(key: name, value: entry) in entries.entries) {
      if (name.length == 2 && entry is Link && entry.targetSync() == volume) {
        return ['drive $name $volume'];
      }
    }
    final letter = _volumeLetters
        .split(' ')
        .where((l) => entries['$l:'] == null && entries['$l::'] == null)
        .firstOrNull;
    if (letter == null) return ['drive: no letter free'];
    if (await _serverRunning(rt, dir)) {
      return ['drive waits for the next session'];
    }
    Link('$drives/$letter:').createSync(volume);
    return ['drive $letter: $volume'];
  } on Object catch (e) {
    return ['drive: ${'$e'.replaceAll('\n', ' ')}'];
  }
}

/// The volume under `/Volumes` that holds [path], by what `mount` printed, if
/// it is local and writable (VD1).
String? volumeIn(String mounts, String path) {
  final line = RegExp(r'^.+? on (/Volumes/.+) \(([^()]*)\)$', multiLine: true);
  String? volume;
  var options = const <String>[];
  for (final match in line.allMatches(mounts)) {
    final root = match[1]!;
    if (!path.startsWith('$root/')) continue;
    // A volume mounted inside another one is the one that holds the path.
    if (volume != null && root.length < volume.length) continue;
    volume = root;
    options = match[2]!.split(', ');
  }
  final usable = options.contains('local') && !options.contains('read-only');
  return usable ? volume : null;
}
