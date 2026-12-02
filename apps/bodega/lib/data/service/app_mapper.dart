import 'package:bodega/domain/entities/library_app.dart';
import 'package:bodega/domain/entities/native_option.dart';
import 'package:engine/engine.dart' hide NativeOption;

/// The engine's applications with their pictures. It reads executables, so it
/// runs inside `Isolate.run`: some games have huge ones (design §3).
List<LibraryApp> libraryApps(String home, List<InstalledApp> apps) {
  final native = <String, bool>{};
  bool nativeEngine(String bottle) =>
      native[bottle] ??= bottleRuntime(home, bottle) == RuntimeKind.mach9;
  // AA1: an ARM64 Windows program runs only on the Native engine, and the
  // list says so before a launch fails.
  final arm64 = <String, Set<String>>{};
  Set<String> arm64In(String bottle) =>
      arm64[bottle] ??= _arm64OrNone(home, bottle);
  // EA2: what a program's fixed backend can be, once per bottle.
  final choices = <String, List<String>>{};
  List<String> backendChoices(String bottle) => choices[bottle] ??= [
    for (final MapEntry(:key, :value) in listBackends(
      home,
      runtime: bottleRuntime(home, bottle),
    ).entries)
      if (value) key,
  ];
  return [
    for (final (app, edit) in [
      for (final app in apps) (app, appEdit(home, app.bottle, app.key)),
    ])
      LibraryApp(
        bottle: app.bottle,
        key: app.key,
        id: app.id,
        title: edit.title ?? app.title,
        ownTitle: app.title,
        exe: app.exe.startsWith('/')
            ? app.exe
            : 'C:\\${app.exe.replaceAll('/', r'\')}',
        args: editedArgs(app, edit),
        editableArgs: edit.args ?? ownArgs(app),
        ownArgs: ownArgs(app),
        env: edit.env,
        iconPath: appIcon(home, app),
        customIcon: edit.icon != null,
        inLibrary: app.inLibrary,
        hud: app.hud,
        nativeEngine: nativeEngine(app.bottle),
        outsideBottle: app.exe.startsWith('/') && !app.exe.startsWith('$home/'),
        arm64: arm64In(app.bottle).contains(app.key),
        nativeOptions: nativeEngine(app.bottle)
            ? {
                for (final option in nativeOptions(home, app.bottle, app.key))
                  NativeOption.values.byName(option.name),
              }
            : const {},
        backend: _backendOrNone(home, app.bottle, app.exe),
        backendChoices: backendChoices(app.bottle),
      ),
  ];
}

/// [arm64Apps] for the library, whose bottles may be gone from under it.
Set<String> _arm64OrNone(String home, String bottle) {
  try {
    return arm64Apps(home, bottle);
  } on EngineFailure {
    return const {};
  }
}

/// [programBackend] for the library, whose bottles may be gone from under it.
String? _backendOrNone(String home, String bottle, String exe) {
  try {
    return programBackend(home, bottle, exe);
  } on EngineFailure {
    return null;
  }
}
