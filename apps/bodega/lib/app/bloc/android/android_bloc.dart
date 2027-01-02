import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bodega/domain/entities/android_problem.dart';
import 'package:bodega/domain/entities/android_live.dart';
import 'package:bodega/domain/entities/android_settings.dart';
import 'package:bodega/domain/entities/android_status.dart';
import 'package:bodega/domain/entities/android_step.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/repository/android_repository.dart';
import 'package:fpdart/fpdart.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:injectable/injectable.dart';

part 'android_bloc.freezed.dart';
part 'android_event.dart';
part 'android_state.dart';

/// Android's section (android-support design §4). App-wide: an install goes on
/// while the user is on another page. One thing at a time: what is asked while
/// another runs is dropped, and the page disables it.
@lazySingleton
class AndroidBloc extends Bloc<AndroidEvent, AndroidState> {
  final AndroidRepository _repository;

  AndroidBloc(this._repository) : super(const AndroidState()) {
    on<AndroidLoadEvent>((_, emit) => _refresh(emit));
    on<AndroidCancelEvent>((_, _) => _repository.cancel());
    on<AndroidInstallEvent>(
      (event, emit) => _work(emit, AndroidStep.downloadingEngine, (
        progress,
      ) async {
        final done = await _repository.install(progress, google: event.google);
        if (done.isLeft() || !event.google) return done;
        return _repository.setGoogle(true, progress);
      }),
    );
    on<AndroidLookEvent>((_, emit) => _look(emit));
    on<AndroidChooseEvent>((event, emit) async {
      final live = state.live;
      if (event.place == AndroidLive.home && live.power == AndroidPower.off) {
        return emit(state.copyWith(live: live.copyWith(place: event.place)));
      }
      _going++;
      emit(
        state.copyWith(
          error: null,
          live: live.copyWith(
            place: event.place,
            power: live.power == AndroidPower.running
                ? AndroidPower.running
                : AndroidPower.starting,
          ),
        ),
      );
      final done = await _repository.choose(
        event.place,
        language: event.language,
      );
      _going--;
      if (done.getLeft().toNullable() case final error?) {
        emit(state.copyWith(error: error));
      }
      await _look(emit);
    });
    on<AndroidTellEvent>((event, emit) async {
      final done = await _repository.tell(event.order, package: event.package);
      if (done.getLeft().toNullable() case final error?) {
        emit(state.copyWith(error: error));
      }
      await _look(emit);
      if (event.order == AndroidOrder.uninstall) await _refresh(emit);
    });
    on<AndroidScreenshotEvent>((_, emit) async {
      final done = await _repository.screenshot();
      emit(
        done.fold(
          (error) => state.copyWith(error: error),
          (path) => state.copyWith(screenshot: path),
        ),
      );
    });
    on<AndroidSettingsEvent>((event, emit) async {
      final done = await switch (event.settings) {
        final settings? => _repository.configure(settings),
        null => _repository.settings(),
      };
      emit(
        done.fold(
          (error) => state.copyWith(error: error),
          (settings) => state.copyWith(settings: settings),
        ),
      );
    });
    on<AndroidOpenEvent>((event, emit) async {
      if (state.step != null) return;
      final done = await _repository.open(
        package: event.package,
        language: event.language,
      );
      emit(state.copyWith(error: done.getLeft().toNullable()));
      await _refresh(emit);
    });
    on<AndroidStopEvent>(
      (_, emit) => _work(emit, AndroidStep.stopping, (_) => _repository.stop()),
    );
    on<AndroidAddAppsEvent>(
      (event, emit) => _work(emit, AndroidStep.installingApp, (progress) async {
        // Dropped before the page ever showed.
        if (state.status == null) await _refresh(emit);
        if (!(state.status?.installed ?? false)) {
          return left(const AppError.android(AndroidProblem.notInstalled));
        }
        for (final path in event.paths) {
          final done = await _repository.installApp(path, progress);
          if (done.isLeft()) return done;
          emit(state.copyWith(added: state.added + 1));
        }
        return right(unit);
      }),
    );
    on<AndroidSetGoogleEvent>(
      (event, emit) => _work(
        emit,
        event.on ? AndroidStep.installingGoogle : AndroidStep.removingGoogle,
        (progress) => _repository.setGoogle(event.on, progress),
      ),
    );
    on<AndroidRemoveEvent>(
      (event, emit) => _work(
        emit,
        AndroidStep.removing,
        (_) => _repository.remove(everything: event.everything),
      ),
    );
  }

  /// Places asked for and not shown yet: until the engine answers for itself,
  /// what the user asked is what shows.
  int _going = 0;

  Future<void> _look(Emitter<AndroidState> emit) async {
    final live = (await _repository.live()).toNullable();
    // One that does not answer now is asked again in a second.
    if (live == null || emit.isDone) return;
    if (_going > 0 && live.power != AndroidPower.running) return;
    emit(state.copyWith(live: live));
  }

  Future<void> _refresh(Emitter<AndroidState> emit) async {
    final status = await _repository.status();
    emit(
      state.copyWith(
        status: status.toNullable() ?? state.status,
        error: status.getLeft().toNullable() ?? state.error,
      ),
    );
  }

  Future<void> _work(
    Emitter<AndroidState> emit,
    AndroidStep first,
    Future<Either<AppError, Unit>> Function(AndroidProgress progress) work,
  ) async {
    if (state.step != null) return;
    emit(state.copyWith(step: first, fraction: null, error: null));
    final done = await work((step, fraction) {
      if (!emit.isDone) emit(state.copyWith(step: step, fraction: fraction));
    });
    final error = done.getLeft().toNullable();
    emit(
      state.copyWith(
        step: null,
        fraction: null,
        // The user cancelled it: nothing to tell.
        error: error is CancelledError ? null : error,
      ),
    );
    await _refresh(emit);
  }
}
