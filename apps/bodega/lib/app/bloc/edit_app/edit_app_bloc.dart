import 'package:bloc/bloc.dart';
import 'package:bodega/app/bloc/run_options/run_options_bloc.dart';
import 'package:bodega/domain/entities/app_changes.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/library_app.dart';
import 'package:bodega/domain/repository/bottle_repository.dart';
import 'package:fpdart/fpdart.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:injectable/injectable.dart';

part 'edit_app_event.dart';
part 'edit_app_state.dart';
part 'edit_app_bloc.freezed.dart';

/// The "Edit…" dialog of an application (AE7).
@injectable
class EditAppBloc extends Bloc<EditAppEvent, EditAppState> {
  final BottleRepository _repository;

  EditAppBloc(this._repository) : super(const EditAppState()) {
    on<EditAppStartEvent>(
      (event, emit) => emit(
        EditAppState(
          app: event.app,
          title: event.app.title,
          args: joinArgs(event.app.editableArgs),
          env: joinEnv(event.app.env),
          backend: event.app.backend ?? 'auto',
        ),
      ),
    );
    on<EditAppChangedEvent>((event, emit) => emit(event.state));
    on<EditAppResetEvent>((event, emit) {
      final app = state.app;
      if (app == null) return;
      emit(
        EditAppState(
          app: app,
          title: app.ownTitle,
          args: joinArgs(app.ownArgs),
          resetIcon: true,
          backend: state.backend,
        ),
      );
    });
    on<EditAppSubmitEvent>(_submit);
  }

  Future<void> _submit(
    EditAppSubmitEvent event,
    Emitter<EditAppState> emit,
  ) async {
    final app = state.app;
    if (app == null || state.isSaving) return;
    final parsed = state.env == joinEnv(app.env)
        ? right<AppError, Map<String, String>>(app.env)
        : parseEnv(state.env);
    if (parsed case Left(value: final error)) {
      return emit(state.copyWith(error: error));
    }
    emit(state.copyWith(isSaving: true, error: null));
    final saved = await _repository.editApp(
      app.bottle,
      app.key,
      AppChanges(
        title: state.title,
        // AE8: text cannot hold every argument, so it counts only if it says
        // something else.
        args: state.args == joinArgs(app.editableArgs)
            ? app.editableArgs
            : state.args == joinArgs(app.ownArgs)
            ? app.ownArgs
            : splitArgs(state.args),
        env: parsed.getOrElse((_) => const {}),
        icon: state.icon,
        resetIcon: state.resetIcon,
        // EA2: only a backend the user changed is sent.
        backend: state.backend == (app.backend ?? 'auto')
            ? null
            : state.backend,
      ),
    );
    saved.match(
      (error) => emit(state.copyWith(isSaving: false, error: error)),
      (_) => emit(state.copyWith(isSaving: false, saved: true)),
    );
  }
}
