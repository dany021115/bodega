import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/backend_info.dart';
import 'package:bodega/domain/entities/gptk_step.dart';
import 'package:bodega/domain/entities/mach9_step.dart';
import 'package:bodega/domain/entities/runtime_block.dart';
import 'package:bodega/domain/entities/runtime_info.dart';
import 'package:bodega/domain/entities/runtime_kind.dart';
import 'package:bodega/domain/repository/backend_repository.dart';
import 'package:fpdart/fpdart.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:injectable/injectable.dart';

part 'backends_event.dart';
part 'backends_state.dart';
part 'backends_bloc.freezed.dart';

/// The engine card's check: [BackendsState.checking] while it runs, and the
/// prefix of its results' keys (PA4).
const mach9Check = 'mach9';

/// What the engine card's check probes, in order (P14).
const mach9Checks = ['mtld3d', 'dxmt', 'wine'];

@lazySingleton
class BackendsBloc extends Bloc<BackendsEvent, BackendsState> {
  final BackendRepository _repository;
  Timer? _poll;
  Timer? _hourly;
  var _cancelled = false;

  /// The Mach9 versions already told of in this run (MA2).
  final Set<String> _told = {};

  BackendsBloc(this._repository)
    : super(BackendsState(releases: _repository.gptkReleases)) {
    on<BackendsLoadEvent>((event, emit) async {
      emit(state.copyWith(error: null));
      await _load(emit);
    });
    on<BackendsCheckMach9Event>((event, emit) async {
      _hourly ??= Timer.periodic(
        const Duration(hours: 1),
        (_) => add(const BackendsEvent.checkMach9()),
      );
      // Offline nothing is said: the next look tries again.
      if ((await _repository.checkMach9()).isLeft()) return;
      final runtimes = (await _repository.runtimes()).getOrElse(
        (_) => state.runtimes,
      );
      emit(state.copyWith(runtimes: runtimes));
      final mach9 = runtimes
          .where((r) => r.kind == RuntimeKind.mach9)
          .firstOrNull;
      final latest = mach9?.latestVersion;
      if (mach9 != null &&
          mach9.updateAvailable &&
          latest != null &&
          _told.add(latest)) {
        emit(state.copyWith(mach9Notice: latest, noticeId: state.noticeId + 1));
      }
    });
    on<BackendsDownloadEvent>((event, emit) async {
      if (state.busy != null) return;
      emit(
        state.copyWith(
          busy: event.name,
          isDownloading: true,
          received: 0,
          total: null,
          error: null,
        ),
      );
      var shown = -1;
      final result = await _repository.download(event.name, (received, total) {
        final mark = total == null ? received >> 20 : received * 100 ~/ total;
        if (mark == shown) return;
        shown = mark;
        emit(state.copyWith(received: received, total: total));
      });
      await _finish(result.map((_) => unit), emit);
    });
    on<BackendsCancelEvent>((event, emit) => _repository.cancelDownload());
    on<BackendsInstallRuntimeEvent>((event, emit) async {
      if (state.busy != null || state.checking != null) return;
      emit(
        state.copyWith(
          busy: event.kind.name,
          isDownloading: false,
          received: 0,
          total: null,
          runtimeStep: null,
          error: null,
        ),
      );
      var shown = -1;
      final result = await _repository.installRuntime(
        event.kind,
        file: event.file,
        // With Mach9.app found, the card offers no box to delete a dmg.
        deleteFile:
            event.file != null &&
            state.deleteDmg &&
            !(state.mach9?.appIsLatest ?? false),
        onProgress: (received, total) {
          final mark = total == null ? received >> 20 : received * 100 ~/ total;
          if (mark == shown) return;
          shown = mark;
          emit(state.copyWith(received: received, total: total));
        },
        onStep: (step) {
          shown = -1;
          emit(
            state.copyWith(
              runtimeStep: step,
              isDownloading:
                  step == Mach9Step.downloading ||
                  step == Mach9Step.downloadingMono,
              received: 0,
              total: null,
            ),
          );
        },
      );
      emit(state.copyWith(runtimeStep: null));
      await _finish(result.map((_) => unit), emit);
    });
    on<BackendsSetDeleteDmgEvent>(
      (event, emit) => emit(state.copyWith(deleteDmg: event.on)),
    );
    on<BackendsInstallFileEvent>((event, emit) async {
      if (state.busy != null) return;
      emit(
        state.copyWith(busy: event.name, received: 0, total: null, error: null),
      );
      await _finish(
        await _repository.installFile(event.name, event.tarball),
        emit,
      );
    });
    on<BackendsInstallGptkEvent>((event, emit) async {
      if (state.busy != null || state.gptkWaiting != null) return;
      final version = event.release.version;
      final dmg = (await _repository.findGptkDmg(version)).toNullable();
      if (dmg != null) return _installDmg(dmg, emit);
      // The page opens Apple's download when this is set; this looks for the
      // dmg every few seconds meanwhile (design §5).
      emit(state.copyWith(gptkWaiting: version, error: null));
      _poll = Timer.periodic(
        const Duration(seconds: 3),
        (_) => add(const BackendsEvent.pollGptk()),
      );
    });
    on<BackendsPollGptkEvent>((event, emit) async {
      final version = state.gptkWaiting;
      if (version == null) return;
      final dmg = (await _repository.findGptkDmg(version)).toNullable();
      if (dmg == null || state.gptkWaiting == null) return;
      _stopWaiting(emit);
      await _installDmg(dmg, emit);
    });
    on<BackendsInstallGptkDmgEvent>((event, emit) async {
      if (state.busy != null) return;
      _stopWaiting(emit);
      await _installDmg(event.dmg, emit);
    });
    on<BackendsCancelGptkEvent>((event, emit) {
      _cancelled = true;
      _stopWaiting(emit);
    });
    on<BackendsCheckEngineEvent>((event, emit) async {
      if (state.busy != null || state.checking != null) return;
      emit(state.copyWith(checking: mach9Check, error: null));
      for (final name in mach9Checks) {
        final result = await _repository.check(event.bottle, name);
        final failed = result.getLeft().toNullable();
        if (failed != null) {
          return emit(state.copyWith(checking: null, error: failed));
        }
        emit(
          state.copyWith(
            results: {
              ...state.results,
              '$mach9Check:$name': result.getRight().toNullable()!,
            },
          ),
        );
      }
      emit(state.copyWith(checking: null));
    });
    on<BackendsCheckEvent>((event, emit) async {
      if (state.busy != null || state.checking != null) return;
      emit(state.copyWith(checking: event.backend, error: null));
      final result = await _repository.check(event.bottle, event.backend);
      result.match(
        (error) => emit(state.copyWith(checking: null, error: error)),
        (results) => emit(
          state.copyWith(
            checking: null,
            results: {...state.results, event.backend: results},
          ),
        ),
      );
    });
  }

  void _stopWaiting(Emitter<BackendsState> emit) {
    _poll?.cancel();
    _poll = null;
    emit(state.copyWith(gptkWaiting: null));
  }

  /// I3, then the check (the card's Check) in the first bottle that can run it.
  Future<void> _installDmg(String dmg, Emitter<BackendsState> emit) async {
    _cancelled = false;
    emit(
      state.copyWith(
        busy: 'd3dmetal',
        received: 0,
        total: null,
        error: null,
        gptkInstalled: null,
      ),
    );
    final result = await _repository.installD3DMetalDmg(
      dmg,
      onStep: (step) => emit(state.copyWith(gptkStep: step)),
      cancelled: () => _cancelled,
    );
    emit(
      state.copyWith(
        gptkStep: null,
        // Installed, even when its version is unknown (E3).
        gptkInstalled: result.match(
          (_) => null,
          (version) => (version: version),
        ),
      ),
    );
    await _finish(result.map((_) => unit), emit);
    if (result.isRight() && state.bottles.isNotEmpty) {
      add(BackendsEvent.check(state.bottles.first, 'd3dmetal'));
    }
  }

  @override
  Future<void> close() {
    _poll?.cancel();
    _hourly?.cancel();
    return super.close();
  }

  Future<void> _finish(
    Either<AppError, Unit> result,
    Emitter<BackendsState> emit,
  ) async {
    result.match(
      (error) =>
          emit(state.copyWith(busy: null, isDownloading: false, error: error)),
      (_) => emit(state.copyWith(busy: null, isDownloading: false)),
    );
    await _load(emit);
  }

  Future<void> _load(Emitter<BackendsState> emit) async {
    final backends = await _repository.list();
    final bottles = await _repository.readyBottles();
    final native = await _repository.readyBottles(runtime: RuntimeKind.mach9);
    final runtimes = await _repository.runtimes();
    emit(
      state.copyWith(
        isLoading: false,
        backends: backends.getOrElse((_) => state.backends),
        bottles: bottles.getOrElse((_) => state.bottles),
        nativeBottles: native.getOrElse((_) => state.nativeBottles),
        runtimes: runtimes.getOrElse((_) => state.runtimes),
        error:
            state.error ??
            backends.getLeft().toNullable() ??
            bottles.getLeft().toNullable() ??
            runtimes.getLeft().toNullable(),
      ),
    );
  }
}
