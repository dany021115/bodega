import 'package:bloc/bloc.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/lan_room.dart';
import 'package:bodega/domain/repository/lan_repository.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

part 'lan_event.dart';
part 'lan_state.dart';
part 'lan_bloc.freezed.dart';

/// The room this computer is in, app-wide, so it lives while you move
/// between pages (LN9).
@lazySingleton
class LanBloc extends Bloc<LanEvent, LanRoomState> {
  final LanRepository _repository;
  var _leaving = false;

  LanBloc(this._repository) : super(const LanRoomState()) {
    on<CheckLanEvent>((event, emit) => _check(emit));
    on<InstallLanEvent>((event, emit) async {
      emit(state.copyWith(busy: true, installFailed: false, failure: null));
      (await _repository.install()).match(
        (failure) => emit(state.copyWith(busy: false, failure: failure)),
        (done) => emit(state.copyWith(busy: false, installFailed: !done)),
      );
      await _check(emit);
    });
    on<UninstallLanEvent>((event, emit) async {
      emit(state.copyWith(busy: true, failure: null));
      (await _repository.uninstall()).match(
        (failure) => emit(state.copyWith(busy: false, failure: failure)),
        (_) => emit(state.copyWith(busy: false)),
      );
      await _check(emit);
    });
    on<OpenLanEvent>(
      (event, emit) => _enter(
        emit,
        LanPhase.opening,
        event.name,
        () => _repository.open(event.name),
      ),
    );
    on<JoinLanEvent>(
      (event, emit) => _enter(
        emit,
        LanPhase.joining,
        event.name,
        () => _repository.join(event.code, event.name),
      ),
    );
    on<LeaveLanEvent>((event, emit) async {
      _leaving = true;
      await _repository.leave();
    });
  }

  Future<void> _check(Emitter<LanRoomState> emit) async {
    (await _repository.status()).match(
      (failure) => emit(state.copyWith(failure: failure)),
      (status) => emit(
        state.copyWith(
          checked: true,
          installed: status.installed,
          manualInstall: status.manualInstall,
          reinstall: status.reinstall,
          name: state.name.isEmpty ? status.name : state.name,
        ),
      ),
    );
  }

  Future<void> _enter(
    Emitter<LanRoomState> emit,
    LanPhase phase,
    String name,
    Future<Either<AppError, Stream<LanRoomInfo>>> Function() start,
  ) async {
    if (state.phase != LanPhase.none) return;
    _leaving = false;
    emit(
      state.copyWith(
        phase: phase,
        name: name,
        room: null,
        error: null,
        failure: null,
      ),
    );
    final opened = await start();
    await opened.match(
      (failure) async =>
          emit(state.copyWith(phase: LanPhase.none, failure: failure)),
      (rooms) => emit.forEach<LanRoomInfo>(
        rooms,
        onData: (room) {
          if (room.ended) {
            final error = _leaving ? null : room.error;
            return state.copyWith(
              phase: LanPhase.none,
              room: null,
              error: error,
              detail: room.detail,
              installed: error != LanError.notInstalled && state.installed,
            );
          }
          final inRoom = room.address != null;
          return state.copyWith(
            phase: switch (phase) {
              LanPhase.opening when inRoom => LanPhase.open,
              LanPhase.joining when inRoom => LanPhase.joined,
              _ => phase,
            },
            room: room,
          );
        },
      ),
    );
    // A stream that ends without saying so: the helper is gone.
    if (state.phase != LanPhase.none) {
      emit(state.copyWith(phase: LanPhase.none, room: null));
    }
  }
}
