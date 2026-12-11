import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/features/history/domain/usecases/get_history_runs_use_case.dart';

class ProfileHistoryRequested extends Equatable {
  const ProfileHistoryRequested({this.force = false});

  final bool force;
  @override
  List<Object?> get props => [force];
}

class ProfileHistoryState extends Equatable {
  const ProfileHistoryState({
    this.loading = false,
    this.total,
    this.error,
    this.available = true,
  });
  final bool loading;
  final int? total;
  final String? error;
  final bool available;
  @override
  List<Object?> get props => [loading, total, error, available];
}

/// The existing limit-one summary request, scoped to the account presentation.
class ProfileHistoryBloc
    extends Bloc<ProfileHistoryRequested, ProfileHistoryState> {
  ProfileHistoryBloc({
    required GetHistoryRunsUseCase? getHistoryRunsUseCase,
    Stream<void>? historyChanges,
  }) : _useCase = getHistoryRunsUseCase,
       super(
         ProfileHistoryState(
           loading: getHistoryRunsUseCase != null,
           available: getHistoryRunsUseCase != null,
         ),
       ) {
    on<ProfileHistoryRequested>((event, emit) async {
      final useCase = _useCase;
      if ((_inFlight && !event.force) || useCase == null) return;
      final version = ++_requestVersion;
      _inFlight = true;
      emit(const ProfileHistoryState(loading: true));
      final result = await useCase(limit: 1);
      if (isClosed || emit.isDone || version != _requestVersion) return;
      _inFlight = false;
      result.fold(
        (failure) => emit(ProfileHistoryState(error: failure.message)),
        (history) => emit(ProfileHistoryState(total: history.pagination.total)),
      );
    });
    _historySubscription = historyChanges?.listen(
      (_) => add(const ProfileHistoryRequested(force: true)),
    );
  }
  final GetHistoryRunsUseCase? _useCase;
  bool _inFlight = false;
  int _requestVersion = 0;
  StreamSubscription<void>? _historySubscription;

  @override
  Future<void> close() async {
    await _historySubscription?.cancel();
    return super.close();
  }
}
