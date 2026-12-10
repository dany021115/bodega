import 'package:bloc/bloc.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/bottle_file.dart';
import 'package:bodega/domain/repository/bottle_files_repository.dart';
import 'package:fpdart/fpdart.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:injectable/injectable.dart';

part 'bottle_files_event.dart';
part 'bottle_files_state.dart';
part 'bottle_files_bloc.freezed.dart';

/// The browser of a bottle's C: drive (BF7, BF8).
@injectable
class BottleFilesBloc extends Bloc<BottleFilesEvent, BottleFilesState> {
  final BottleFilesRepository _repository;

  /// Counts what the user asked for: an answer to anything but the last is
  /// dropped, so a slow search never covers the folder opened after it.
  int _asked = 0;

  BottleFilesBloc(this._repository) : super(const BottleFilesState()) {
    on<BottleFilesLoadEvent>((event, emit) async {
      emit(BottleFilesState(bottle: event.bottle));
      // Without them every program can still be added: the add flow says
      // when one already is.
      final keys = await _repository.appKeys(event.bottle);
      emit(state.copyWith(appKeys: keys.getOrElse((_) => const {})));
      await _open(r'C:\', emit);
    });
    on<BottleFilesOpenEvent>((event, emit) => _open(event.windowsPath, emit));
    on<BottleFilesUpEvent>((event, emit) async {
      if (state.parent case final parent?) await _open(parent, emit);
    });
    on<BottleFilesSearchEvent>(_search);
  }

  Future<void> _open(String windowsPath, Emitter<BottleFilesState> emit) async {
    final asked = ++_asked;
    emit(
      state.copyWith(
        isLoading: true,
        isSearching: false,
        query: '',
        results: null,
        error: null,
      ),
    );
    final result = await _repository.folder(state.bottle, windowsPath);
    if (asked != _asked) return;
    switch (result) {
      case Left(value: final error):
        // The folder shown stays, under the error.
        emit(state.copyWith(isLoading: false, error: error));
      case Right(value: final folder):
        emit(
          state.copyWith(
            isLoading: false,
            folder: folder.windowsPath,
            entries: folder.entries,
          ),
        );
    }
  }

  Future<void> _search(
    BottleFilesSearchEvent event,
    Emitter<BottleFilesState> emit,
  ) async {
    final asked = ++_asked;
    final text = event.text.trim();
    if (text.isEmpty) {
      return emit(
        state.copyWith(
          query: '',
          results: null,
          isSearching: false,
          error: null,
        ),
      );
    }
    emit(state.copyWith(query: text, isSearching: true, error: null));
    final result = await _repository.find(state.bottle, text, state.folder);
    if (asked != _asked) return;
    result.match(
      (error) => emit(state.copyWith(isSearching: false, error: error)),
      (search) => emit(state.copyWith(isSearching: false, results: search)),
    );
  }
}
