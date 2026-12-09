import 'package:bloc/bloc.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/repository/storage_repository.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:injectable/injectable.dart';

part 'storage_event.dart';
part 'storage_state.dart';
part 'storage_bloc.freezed.dart';

@injectable
class StorageBloc extends Bloc<StorageEvent, StorageState> {
  final StorageRepository _repository;

  StorageBloc(this._repository) : super(const StorageState()) {
    on<LoadStorageEvent>((event, emit) => _load(emit));
    on<ClearDownloadsEvent>((event, emit) async {
      await (await _repository.clearDownloads()).match(
        (error) async => emit(state.copyWith(error: error)),
        (_) => _load(emit),
      );
    });
    on<ChooseFolderEvent>((event, emit) async {
      await (await _repository.chooseFolder(event.folder)).match(
        (error) async => emit(state.copyWith(error: error)),
        (_) => _load(emit),
      );
    });
  }

  Future<void> _load(Emitter<StorageState> emit) async {
    (await _repository.load()).match(
      (error) => emit(state.copyWith(error: error)),
      (storage) => emit(
        StorageState(
          folder: storage.folder,
          downloads: storage.downloads,
          next: storage.next,
          custom: storage.custom,
        ),
      ),
    );
  }
}
