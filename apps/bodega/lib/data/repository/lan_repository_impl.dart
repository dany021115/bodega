import 'dart:isolate';

import 'package:bodega/data/service/engine_home.dart';
import 'package:bodega/data/service/preference.dart';
import 'package:bodega/data/service/repository_call.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/lan_room.dart';
import 'package:bodega/domain/repository/lan_repository.dart';
import 'package:engine/engine.dart' as engine;
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

@LazySingleton(as: LanRepository)
class LanRepositoryImpl implements LanRepository {
  final EngineHome _home;
  final Preferences _preferences;
  engine.LanRoom? _room;

  LanRepositoryImpl(this._home, this._preferences);

  @override
  Future<Either<AppError, LanStatus>> status() => repositoryCall(
    () async => LanStatus(
      installed: await engine.lanInstalled(),
      manualInstall: engine.lanManualInstall(_home.path),
      name: _preferences.getLanName() ?? '',
    ),
  );

  @override
  Future<Either<AppError, bool>> install() =>
      repositoryCall(() => engine.lanInstall(_home.path));

  @override
  Future<Either<AppError, bool>> uninstall() =>
      repositoryCall(engine.lanUninstall);

  @override
  Future<Either<AppError, Stream<LanRoomInfo>>> open(String name) => _start(
    name,
    (home, ports) => engine.LanRoom.open(home, name: name, ports: ports),
  );

  @override
  Future<Either<AppError, Stream<LanRoomInfo>>> join(
    String code,
    String name,
  ) => _start(
    name,
    (home, ports) =>
        engine.LanRoom.join(home, code: code, name: name, ports: ports),
  );

  Future<Either<AppError, Stream<LanRoomInfo>>> _start(
    String name,
    Future<engine.LanRoom> Function(
      String home,
      Future<Set<int>> Function() ports,
    )
    start,
  ) => repositoryCall(() async {
    await _preferences.saveLanName(name);
    final home = _home.path;
    // Off the UI isolate: listing a bottle's ports reads every open file of
    // its Wine processes (AP12).
    final room = await start(
      home,
      () => Isolate.run(() => engine.lanPorts(home)),
    );
    _room = room;
    return room.states.map(lanRoomInfoOf);
  });

  @override
  Future<void> leave() async {
    final room = _room;
    _room = null;
    await room?.leave();
  }
}

/// The domain's view of the helper's [state].
LanRoomInfo lanRoomInfoOf(engine.LanState state) {
  final error = state.closed ? 'closed' : state.error;
  return LanRoomInfo(
    code: state.code,
    address: state.address,
    players: [
      for (final p in state.players)
        LanPlayer(
          name: p.name,
          address: p.address,
          path: LanPath.values.firstWhere(
            (path) => path.name == p.path,
            orElse: () => LanPath.unknown,
          ),
        ),
    ],
    error: switch (error) {
      null => state.ended && state.address == null ? LanError.other : null,
      'not-installed' => LanError.notInstalled,
      'busy' => LanError.busy,
      'bad-code' => LanError.badCode,
      'wrong-code' => LanError.wrongCode,
      'full' => LanError.full,
      'closed' => LanError.closed,
      'relay' || 'bad-relay' => LanError.relay,
      'overlap' => LanError.overlap,
      'connect' => LanError.connect,
      'lost' => LanError.lost,
      _ => LanError.other,
    },
    detail: error,
    ended: state.ended,
  );
}
