import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/bottle_ports.dart';
import 'package:bodega/domain/repository/ports_repository.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:injectable/injectable.dart';

part 'ports_event.dart';
part 'ports_state.dart';
part 'ports_bloc.freezed.dart';

/// The ports dialog of a running app (AP9–AP12): its bottle's sockets, read
/// again every [refreshEvery] until it stops or closes.
@injectable
class PortsBloc extends Bloc<PortsEvent, PortsState> {
  /// How often the list is read again (AP12).
  @visibleForTesting
  static Duration refreshEvery = const Duration(seconds: 2);

  final PortsRepository _repository;
  Timer? _timer;

  /// A read on its way: a tick that comes meanwhile is skipped (AP12).
  bool _reading = false;

  PortsBloc(this._repository) : super(const PortsState()) {
    on<PortsStartEvent>((event, emit) async {
      _timer?.cancel();
      emit(PortsState(bottle: event.bottle, exe: event.exe));
      _timer = Timer.periodic(
        refreshEvery,
        (_) => add(const PortsEvent.refresh()),
      );
      await _read(emit);
    });
    on<PortsRefreshEvent>((event, emit) => _read(emit));
    on<PortsStopEvent>((event, emit) {
      _timer?.cancel();
      _timer = null;
      emit(state.copyWith(stopped: true));
    });
  }

  Future<void> _read(Emitter<PortsState> emit) async {
    final bottle = state.bottle;
    if (bottle == null || state.stopped || _reading) return;
    _reading = true;
    try {
      final result = await _repository.ports(bottle);
      if (state.stopped) return;
      result.match(
        (error) => emit(state.copyWith(isLoading: false, error: error)),
        (ports) =>
            emit(state.copyWith(isLoading: false, ports: ports, error: null)),
      );
    } finally {
      _reading = false;
    }
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
