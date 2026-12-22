import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/features/history/domain/entities/entities.dart';
import 'package:numlab_frontend/features/profile/presentation/bloc/profile_history_bloc.dart';

import '../../../../support/phase_six_support.dart';

Future<void> _flush() => Future<void>.delayed(Duration.zero);
void main() {
  test(
    'summary takes total from metadata and sends the existing limit-one request',
    () async {
      final useCase = PhaseSixHistoryUseCase();
      final bloc = ProfileHistoryBloc(getHistoryRunsUseCase: useCase)
        ..add(const ProfileHistoryRequested());
      await _flush();
      expect(useCase.limits, [1]);
      expect(bloc.state.total, 42);
      expect(bloc.state.loading, isFalse);
      await bloc.close();
    },
  );
  test('unavailable summary does not manufacture zero calculations', () async {
    final bloc = ProfileHistoryBloc(getHistoryRunsUseCase: null)
      ..add(const ProfileHistoryRequested());
    await _flush();
    expect(bloc.state.total, isNull);
    expect(bloc.state.available, isFalse);
    expect(bloc.state.loading, isFalse);
    await bloc.close();
  });
  test(
    'rapid refreshes deduplicate and failure is manually retryable',
    () async {
      final useCase = PhaseSixHistoryUseCase();
      final pending = Completer<Either<Failure, PaginatedHistory>>();
      useCase.handler = () => pending.future;
      final bloc = ProfileHistoryBloc(getHistoryRunsUseCase: useCase)
        ..add(const ProfileHistoryRequested())
        ..add(const ProfileHistoryRequested());
      await _flush();
      expect(useCase.limits, [1]);
      expect(bloc.state.loading, isTrue);
      pending.complete(const Left(NetworkFailure(message: 'Offline')));
      await _flush();
      expect(bloc.state.error, 'Offline');
      useCase.handler = null;
      bloc.add(const ProfileHistoryRequested());
      await _flush();
      expect(useCase.limits, [1, 1]);
      expect(bloc.state.total, 42);
      await bloc.close();
    },
  );
  test('disposed summary cannot publish a late response', () async {
    final useCase = PhaseSixHistoryUseCase();
    final pending = Completer<Either<Failure, PaginatedHistory>>();
    useCase.handler = () => pending.future;
    final bloc = ProfileHistoryBloc(getHistoryRunsUseCase: useCase)
      ..add(const ProfileHistoryRequested());
    await _flush();
    final closed = bloc.close();
    pending.complete(const Left(NetworkFailure(message: 'Late')));
    await closed;
    expect(bloc.isClosed, isTrue);
    expect(bloc.state.error, isNull);
  });
}
