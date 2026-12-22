import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/features/explanations/domain/entities/explanation_update.dart';
import 'package:numlab_frontend/features/explanations/domain/usecases/explain_use_case.dart';
import 'package:numlab_frontend/features/explanations/presentation/bloc/explanation_event.dart';
import 'package:numlab_frontend/features/explanations/presentation/bloc/explanation_state.dart';

/// Explicit events own progress, completion and invalidation of a single stream.
class ExplanationBloc extends Bloc<ExplanationEvent, ExplanationState> {
  ExplanationBloc({required ExplainUseCase explainUseCase})
    : _explainUseCase = explainUseCase,
      super(const ExplanationInitial()) {
    on<ExplanationRequested>(_onRequested);
    on<ExplanationStreamUpdated>(_onUpdated);
    on<ExplanationStreamEnded>(_onEnded);
    on<ExplanationPreloaded>((event, emit) {
      _invalidate();
      emit(ExplanationSuccess(explanation: event.explanation));
    });
    on<ExplanationReset>((event, emit) {
      _invalidate();
      emit(const ExplanationInitial());
    });
    on<ExplanationWaitElapsed>((event, emit) {
      final current = state;
      if (event.requestVersion == _requestVersion &&
          current is ExplanationLoading) {
        emit(
          ExplanationLoading(
            previousExplanation: current.previousExplanation,
            partialText: current.partialText,
            isSlow: true,
          ),
        );
      }
    });
  }

  final ExplainUseCase _explainUseCase;
  int _requestVersion = 0;
  Timer? _slowRequestTimer;
  StreamSubscription<Either<Failure, ExplanationUpdate>>? _subscription;

  void _invalidate() {
    _requestVersion++;
    _slowRequestTimer?.cancel();
    unawaited(_subscription?.cancel());
    _subscription = null;
  }

  void _onRequested(
    ExplanationRequested event,
    Emitter<ExplanationState> emit,
  ) {
    if (state is ExplanationLoading) return;
    final previous = state.currentExplanation;
    _invalidate();
    final version = _requestVersion;
    emit(ExplanationLoading(previousExplanation: previous));
    _slowRequestTimer = Timer(const Duration(seconds: 5), () {
      if (!isClosed) add(ExplanationWaitElapsed(version));
    });
    _subscription = _explainUseCase
        .stream(
          solverResult: event.solverResult,
          focus: event.focus,
          includeGraphSummary: event.includeGraphSummary,
        )
        .listen(
          (update) {
            if (!isClosed) add(ExplanationStreamUpdated(version, update));
          },
          onError: (Object error, StackTrace stack) {
            if (!isClosed) {
              add(
                ExplanationStreamUpdated(
                  version,
                  const Left(
                    ServerFailure(
                      message: 'The explanation was interrupted. Please retry.',
                    ),
                  ),
                ),
              );
            }
          },
          onDone: () {
            if (!isClosed) add(ExplanationStreamEnded(version));
          },
        );
  }

  void _onUpdated(
    ExplanationStreamUpdated event,
    Emitter<ExplanationState> emit,
  ) {
    final current = state;
    if (event.requestVersion != _requestVersion ||
        current is! ExplanationLoading) {
      return;
    }
    event.update.fold(
      (failure) {
        _slowRequestTimer?.cancel();
        emit(
          ExplanationFailure(
            failure: failure,
            previousExplanation: current.previousExplanation,
            partialText: current.partialText,
          ),
        );
      },
      (update) {
        if (update.result case final result?) {
          _slowRequestTimer?.cancel();
          emit(ExplanationSuccess(explanation: result));
        } else {
          emit(
            ExplanationLoading(
              previousExplanation: current.previousExplanation,
              partialText: current.partialText + update.text,
              isSlow: current.isSlow,
            ),
          );
        }
      },
    );
  }

  void _onEnded(ExplanationStreamEnded event, Emitter<ExplanationState> emit) {
    if (event.requestVersion != _requestVersion) return;
    _slowRequestTimer?.cancel();
    _subscription = null;
    final current = state;
    if (current is ExplanationLoading) {
      emit(
        ExplanationFailure(
          failure: const ServerFailure(
            message: 'The explanation was interrupted. Please retry.',
          ),
          previousExplanation: current.previousExplanation,
          partialText: current.partialText,
        ),
      );
    }
  }

  @override
  Future<void> close() {
    _invalidate();
    return super.close();
  }
}
