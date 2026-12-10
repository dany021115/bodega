import 'package:bloc/bloc.dart';
import 'package:fpdart/fpdart.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/bottle.dart';
import 'package:bodega/domain/repository/bottle_repository.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:injectable/injectable.dart';

part 'bottles_event.dart';
part 'bottles_state.dart';
part 'bottles_bloc.freezed.dart';

/// The bottles of the sidebar.
@lazySingleton
class BottlesBloc extends Bloc<BottlesEvent, BottlesState> {
  final BottleRepository _repository;

  BottlesBloc(this._repository) : super(const BottlesState()) {
    on<BottlesDuplicateEvent>((event, emit) async {
      // One at a time: the page shows it busy.
      if (state.duplicating != null) return;
      emit(
        state.copyWith(
          duplicating: event.name,
          duplicated: null,
          duplicateError: null,
        ),
      );
      final result = await _repository.duplicateBottle(
        event.name,
        event.newName,
        stop: event.stop,
      );
      final id = state.duplicateId + 1;
      if (result case Left(value: final error)) {
        return emit(
          state.copyWith(
            duplicating: null,
            duplicateError: error,
            duplicateId: id,
          ),
        );
      }
      // The list first, so that the copy is in the sidebar when it is told.
      final listed = await _repository.list();
      emit(
        state.copyWith(
          duplicating: null,
          duplicated: event.newName,
          duplicateId: id,
          bottles: listed.getOrElse((_) => state.bottles),
        ),
      );
    });
    on<BottlesLoadEvent>((event, emit) async {
      final result = await _repository.list();
      result.match(
        (error) => emit(state.copyWith(isLoading: false, error: error)),
        (bottles) => emit(
          state.copyWith(isLoading: false, bottles: bottles, error: null),
        ),
      );
    });
  }
}
