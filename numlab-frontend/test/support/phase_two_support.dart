import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/features/auth/domain/entities/user.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_result.dart';
import 'package:numlab_frontend/features/solvers/domain/usecases/execute_solver_use_case.dart';

class ShellTestAuth extends Fake implements AuthBloc {
  ShellTestAuth(this.current);
  AuthState current;
  final controller = StreamController<AuthState>.broadcast();
  final events = <AuthEvent>[];

  @override
  AuthState get state => current;
  @override
  Stream<AuthState> get stream => controller.stream;
  @override
  void add(AuthEvent event) => events.add(event);
  void change(AuthState state) {
    current = state;
    controller.add(state);
  }

  @override
  Future<void> close() => controller.close();
}

class ShellTestExecute extends Fake implements ExecuteSolverUseCase {
  int calls = 0;

  @override
  Future<Either<Failure, SolverResult>> call({
    required String solverId,
    required Map<String, dynamic> payload,
    String? accessToken,
  }) async {
    calls++;
    return Right(
      SolverResult(method: solverId, finalAnswer: const {'root': 2}),
    );
  }
}

final shellTestUser = User(
  id: 'student-42',
  email: 'student@example.com',
  emailVerified: true,
  createdAt: DateTime(2026),
);
