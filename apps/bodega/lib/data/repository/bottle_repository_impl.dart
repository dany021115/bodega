import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:bodega/data/service/app_mapper.dart';
import 'package:bodega/data/service/code_mapper.dart';
import 'package:bodega/data/service/engine_home.dart';
import 'package:bodega/data/service/repository_call.dart';
import 'package:bodega/domain/entities/app_changes.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/bottle.dart';
import 'package:bodega/domain/entities/bottle_detail.dart';
import 'package:bodega/domain/entities/bottle_step.dart';
import 'package:bodega/domain/entities/native_move_step.dart';
import 'package:bodega/domain/entities/native_option.dart';
import 'package:bodega/domain/entities/retina_mode.dart';
import 'package:bodega/domain/entities/runtime_kind.dart';
import 'package:bodega/domain/entities/user_name_problem.dart';
import 'package:bodega/domain/repository/bottle_repository.dart';
import 'package:engine/engine.dart' as engine;
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

@LazySingleton(as: BottleRepository)
class BottleRepositoryImpl implements BottleRepository {
  static const _maxLogLines = 2000;

  final EngineHome _home;

  BottleRepositoryImpl(this._home);

  @override
  Future<Either<AppError, List<Bottle>>> list() => repositoryCall(
    () => [
      for (final bottle in engine.listBottles(_home.path))
        Bottle(
          name: bottle.name,
          ready: bottle.ready,
          runtime: runtimeKindOf(bottle.runtime),
        ),
    ],
  );

  @override
  Future<Either<AppError, BottleDetail>> detail(String name) {
    final home = _home.path;
    return repositoryCall(() => Isolate.run(() => _detail(home, name)));
  }

  @override
  Future<Either<AppError, Unit>> setBackend(
    String name,
    String backend, {
    String? exe,
  }) => repositoryCall(() {
    engine.setBackend(_home.path, name, backend, exe: exe);
    return unit;
  });

  @override
  Future<Either<AppError, Unit>> setSync(String name, String sync) =>
      repositoryCall(() async {
        await engine.setSync(_home.path, name, sync);
        return unit;
      });

  @override
  Future<Either<AppError, Unit>> setHighRes(String name, bool value) =>
      repositoryCall(() async {
        await engine.setHighRes(_home.path, name, value);
        return unit;
      });

  @override
  Future<Either<AppError, Unit>> setUser(String name, String? user) =>
      repositoryCall(() async {
        await engine.setBottleUser(_home.path, name, user);
        return unit;
      });

  @override
  UserNameProblem? userProblem(String user) {
    final problem = engine.badUser(user.trim());
    return problem == null ? null : userNameProblemOf(problem);
  }

  @override
  Future<Either<AppError, Unit>> setWindowsVersion(
    String name,
    String version,
  ) => repositoryCall(() async {
    await engine.setWindowsVersion(_home.path, name, version);
    return unit;
  });

  @override
  Future<Either<AppError, Unit>> setOptions(
    String name, {
    bool? dlss,
    bool? lanPlay,
    bool? metal4,
    bool? avx,
    bool? dxvkAsync,
    String? gpu,
    bool? gamemode,
    Map<String, String>? env,
  }) => repositoryCall(() {
    engine.setBottleOptions(
      _home.path,
      name,
      dlss: dlss,
      lanPlay: lanPlay,
      metal4: metal4,
      avx: avx,
      dxvkAsync: dxvkAsync,
      gpu: gpu,
      gamemode: gamemode,
      env: env,
    );
    return unit;
  });

  @override
  Future<Either<AppError, Unit>> delete(String name) =>
      repositoryCall(() async {
        await engine.removeBottle(_home.path, name);
        return unit;
      });

  @override
  Future<Either<AppError, Unit>> editApp(
    String name,
    String key,
    AppChanges changes,
  ) => repositoryCall(() {
    // The picture first: it is what can be refused, and then nothing else is
    // saved (AE9).
    if (changes.icon != null || changes.resetIcon) {
      engine.setAppIcon(_home.path, name, key, changes.icon);
    }
    engine.editApp(
      _home.path,
      name,
      key,
      title: changes.title,
      args: changes.args,
      env: changes.env,
    );
    // EA2: the program's fixed backend, only when it changed.
    if (changes.backend case final backend?) {
      final exe = engine
          .bottleApps(_home.path, name)
          .firstWhere((app) => app.key == key)
          .exe;
      final current = engine.programBackend(_home.path, name, exe) ?? 'auto';
      if (backend != current) {
        engine.setBackend(_home.path, name, backend, exe: exe);
      }
    }
    return unit;
  });

  @override
  Future<Either<AppError, Unit>> hideApp(String name, String key) =>
      repositoryCall(() {
        engine.hideApp(_home.path, name, key);
        return unit;
      });

  @override
  Future<Either<AppError, Unit>> showApp(String name, String key) =>
      repositoryCall(() {
        engine.showApp(_home.path, name, key);
        return unit;
      });

  @override
  Future<Either<AppError, Unit>> create(
    String name, {
    String windows = 'win11',
    String backend = 'auto',
    RuntimeKind runtime = RuntimeKind.bodega,
    void Function(BottleStep step)? onStep,
  }) => repositoryCall(() async {
    // MA4: Mono last, so a bottle whose Mono fails is still made (MB5).
    final kind = engineRuntimeOf(runtime);
    onStep?.call(BottleStep.prefix);
    await engine.createBottle(_home.path, name, runtime: kind, mono: false);
    await engine.setWindowsVersion(_home.path, name, windows);
    engine.setBackend(_home.path, name, backend);
    if (kind == engine.RuntimeKind.mach9) {
      onStep?.call(BottleStep.mono);
      await engine.installMono(_home.path, name);
    }
    return unit;
  });

  @override
  Future<Either<AppError, Unit>> installMono(String name) =>
      repositoryCall(() async {
        await engine.installMono(_home.path, name);
        return unit;
      });

  @override
  Future<Either<AppError, Unit>> renameBottle(String name, String newName) =>
      repositoryCall(() async {
        await engine.renameBottle(_home.path, name, newName);
        return unit;
      });

  @override
  Future<Either<AppError, Unit>> exportBottle(
    String name,
    String file, {
    bool stop = false,
  }) => repositoryCall(() async {
    await engine.exportBottle(_home.path, name, file, stop: stop);
    return unit;
  });

  @override
  Future<Either<AppError, String>> importBottle(String file) =>
      repositoryCall(() => engine.importBottle(_home.path, file));

  @override
  Future<Either<AppError, Unit>> duplicateBottle(
    String name,
    String newName, {
    bool stop = false,
  }) => repositoryCall(() async {
    await engine.duplicateBottle(_home.path, name, newName, stop: stop);
    return unit;
  });

  @override
  Future<Either<AppError, Unit>> setInLibrary(
    String name,
    String key,
    bool value,
  ) => repositoryCall(() {
    engine.setInLibrary(_home.path, name, key, value);
    return unit;
  });

  @override
  Future<Either<AppError, Unit>> setHud(String name, String key, bool value) =>
      repositoryCall(() {
        engine.setAppHud(_home.path, name, key, value);
        return unit;
      });

  @override
  Future<Either<AppError, Unit>> setRetina(String name, RetinaMode mode) =>
      repositoryCall(() async {
        await engine.setRetina(_home.path, name, mode.name);
        return unit;
      });

  @override
  Future<Either<AppError, List<String>>> moveTo(
    String name,
    RuntimeKind to,
    void Function(NativeMoveStep step) onStep,
  ) => repositoryCall(
    () => engine.moveBottle(
      _home.path,
      name,
      to: engine.RuntimeKind.values.byName(to.name),
      onStep: (step) => onStep(NativeMoveStep.values.byName(step.name)),
    ),
  );

  @override
  Future<Either<AppError, Unit>> setNativeOption(
    String name,
    String key,
    NativeOption option,
    bool on,
  ) => repositoryCall(() {
    engine.setNativeOption(
      _home.path,
      name,
      key,
      engine.NativeOption.values.byName(option.name),
      on: on,
    );
    return unit;
  });

  @override
  Future<Either<AppError, List<String>>> logLines(String path) =>
      repositoryCall(() async {
        final lines = ListQueue<String>();
        final stream = File(path)
            .openRead()
            .transform(const Utf8Decoder(allowMalformed: true))
            .transform(const LineSplitter());
        await for (final line in stream) {
          lines.add(line);
          if (lines.length > _maxLogLines) lines.removeFirst();
        }
        return lines.toList();
      });
}

BottleDetail _detail(String home, String name) {
  final settings = engine.bottleSettings(home, name);
  // Files only: this runs in another isolate, so no listRuntimes (MA4).
  final runtime = engine.bottleRuntime(home, name);
  return BottleDetail(
    name: name,
    runtime: runtimeKindOf(runtime),
    monoMissing: engine.monoMissing(home, name),
    ready: engine.listBottles(home).any((b) => b.name == name && b.ready),
    backend: settings.backend,
    sync: settings.sync,
    highRes: settings.highRes,
    retina: RetinaMode.values.byName(settings.retina),
    nativeInstalled: _nativeInstalled(home),
    dlss: settings.dlss,
    mach9Dlss: engine.mach9Dlss(home),
    lanPlay: settings.lanPlay,
    metal4: settings.metal4,
    avx: settings.avx,
    dxvkAsync: settings.dxvkAsync,
    gpu: settings.gpu,
    gamemode: settings.gamemode,
    windows: settings.windows,
    user: settings.user,
    macUser: engine.hostUser,
    driveC: '${engine.bottleDir(home, name)}/prefix/drive_c',
    apps: libraryApps(home, engine.bottleApps(home, name)),
    exceptions: [
      for (final MapEntry(:key, :value) in settings.programs.entries)
        if (value.backend case final backend?)
          ProgramBackend(exe: key, backend: backend),
    ],
    env: settings.env,
    hiddenApps: [
      for (final app in engine.hiddenApps(home, name))
        HiddenApp(key: app.key, title: app.title),
    ],
    logs: [
      for (final log in engine.bottleLogs(home, name))
        BottleLogEntry(
          path: log.path,
          name: log.name,
          modified: log.modified,
          exitCode: log.exitCode,
        ),
    ],
    installedBackends: [
      for (final MapEntry(:key, :value)
          in engine.listBackends(home, runtime: runtime).entries)
        if (value) key,
    ],
  );
}

/// Whether the Native engine's runtime is there: files only, as [_detail]
/// runs in another isolate (PA8).
bool _nativeInstalled(String home) {
  try {
    engine.runtimeDir(home, engine.RuntimeKind.mach9);
    return true;
  } on engine.RuntimeNotInstalled {
    return false;
  }
}
