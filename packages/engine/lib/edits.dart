part of 'engine.dart';

/// What the user changed of one application (AE1). Null or empty is as it
/// came; [icon] is a file name in the bottle's `icons/`.
typedef AppEdit = ({
  String? title,
  List<String>? args,
  Map<String, String> env,
  String? icon,
});

const AppEdit _noEdit = (title: null, args: null, env: {}, icon: null);
const _maxIcon = 16 << 20;

AppEdit _editOf(Map<String, dynamic> json) => (
  title: json['title'] as String?,
  args: switch (json['args']) {
    final List<dynamic> args => List<String>.from(args),
    _ => null,
  },
  env: Map<String, String>.from((json['env'] ?? const {}) as Map),
  icon: json['icon'] as String?,
);

Map<String, dynamic> _editJson(AppEdit edit) => {
  'title': ?edit.title,
  'args': ?edit.args,
  if (edit.env.isNotEmpty) 'env': edit.env,
  'icon': ?edit.icon,
};

bool _isSteamGame(String key) => key.startsWith('steam:');

/// The edit of the application [key] of [bottle], empty if it has none.
AppEdit appEdit(String home, String bottle, String key) =>
    _readStore(_existing(home, bottle)).edits[key] ?? _noEdit;

/// What [app] is started with once edited (AE4).
List<String> editedArgs(InstalledApp app, AppEdit edit) => _isSteamGame(app.key)
    ? [...app.args, ...?edit.args]
    : edit.args ?? app.args;

/// The part of [editedArgs] the user may change (AE4).
List<String> ownArgs(InstalledApp app) =>
    _isSteamGame(app.key) ? const [] : app.args;

/// Keeps the title, arguments and variables of the application [key] (AE1).
/// What is null, blank or the app's own goes back to it.
void editApp(
  String home,
  String bottle,
  String key, {
  String? title,
  List<String>? args,
  Map<String, String> env = const {},
}) {
  final app = _appWithKey(home, bottle, key);
  final name = title?.trim() ?? '';
  final own = ownArgs(app);
  final same =
      args == null ||
      args.length == own.length &&
          [for (var i = 0; i < own.length; i++) args[i] == own[i]]
              .every((equal) => equal);
  _saveEdit(_existing(home, bottle), key, (
    title: name.isEmpty || name == app.title ? null : name,
    args: same ? null : args,
    env: env,
    icon: appEdit(home, bottle, key).icon,
  ));
}

/// Gives the application [key] the picture [source], or its own back with null
/// (AE5).
void setAppIcon(String home, String bottle, String key, String? source) {
  final dir = _existing(home, bottle);
  _appWithKey(home, bottle, key);
  final old = appEdit(home, bottle, key);
  String? name;
  if (source != null) {
    final (extension, bytes) = _picture(source);
    final stamp = DateTime.now().microsecondsSinceEpoch;
    name = 'edit-${_keyHash(key)}-$stamp.$extension';
    File('$dir/icons/$name')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(bytes);
  }
  _saveEdit(dir, key, (
    title: old.title,
    args: old.args,
    env: old.env,
    icon: name,
  ));
  _deleteIcon(dir, old.icon);
}

void _saveEdit(String dir, String key, AppEdit edit) {
  final store = _readStore(dir);
  _editJson(edit).isEmpty ? store.edits.remove(key) : store.edits[key] = edit;
  _writeStore(dir, store);
}

/// The edit's picture, only ever a file of the bottle's own `icons/`.
File? _iconFile(String dir, String? name) =>
    name == null || !RegExp(r'^edit-[0-9a-z.-]+$').hasMatch(name)
    ? null
    : File('$dir/icons/$name');

void _deleteIcon(String dir, String? name) {
  final file = _iconFile(dir, name);
  if (file != null && file.existsSync()) file.deleteSync();
}

/// [source]'s kind, by its first bytes, and what to keep of it (AE5).
(String, Uint8List) _picture(String source) {
  final file = File(source);
  if (!file.existsSync()) throw MissingFile(source);
  final bad = BadChoice(ChoiceKind.icon, source);
  final open = file.openSync();
  final Uint8List head;
  try {
    head = open.readSync(12);
  } finally {
    open.closeSync();
  }
  if (head.length < 12) throw bad;
  bool at(int offset, List<int> magic) =>
      [for (var i = 0; i < magic.length; i++) head[offset + i] == magic[i]]
          .every((equal) => equal);
  if (at(0, const [0x4D, 0x5A])) {
    try {
      return ('ico', _peIcon(source) ?? (throw bad));
    } on EngineFailure {
      rethrow;
    } on Object {
      throw bad;
    }
  }
  final extension = at(0, const [0x89, 0x50, 0x4E, 0x47])
      ? 'png'
      : at(0, const [0xFF, 0xD8, 0xFF])
      ? 'jpg'
      : at(0, 'GIF8'.codeUnits)
      ? 'gif'
      : at(0, 'RIFF'.codeUnits) && at(8, 'WEBP'.codeUnits)
      ? 'webp'
      : at(0, 'BM'.codeUnits)
      ? 'bmp'
      : at(0, const [0, 0, 1, 0])
      ? 'ico'
      : throw bad;
  if (file.lengthSync() > _maxIcon) throw bad;
  return (extension, file.readAsBytesSync());
}
