import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/solver_discovery_bloc.dart';

void main() {
  test(
    'starts with the complete immutable registry in registry order',
    () async {
      final bloc = SolverDiscoveryBloc();
      addTearDown(bloc.close);
      expect(bloc.state.methods, orderedEquals(SolverMethodRegistry.all));
      expect(() => bloc.state.methods.clear(), throwsUnsupportedError);
    },
  );

  test(
    'search intersects category, ignores case and extra whitespace',
    () async {
      final bloc = SolverDiscoveryBloc();
      addTearDown(bloc.close);
      bloc.add(const SolverDiscoveryQueryChanged('  NEWTON   '));
      await bloc.stream.first;
      expect(bloc.state.methods.length, greaterThan(1));
      bloc.add(
        const SolverDiscoveryCategoryChanged(SolverCategory.rootFinding),
      );
      await bloc.stream.first;
      expect(bloc.state.methods.map((method) => method.id), ['newton-raphson']);
      expect(bloc.state.query, '  NEWTON   ');
      bloc.add(const SolverDiscoveryQueryChanged('no-such-solver'));
      await bloc.stream.first;
      expect(bloc.state.methods, isEmpty);
      bloc.add(const SolverDiscoveryCleared());
      await bloc.stream.first;
      expect(bloc.state.query, isEmpty);
      expect(bloc.state.category, isNull);
      expect(bloc.state.methods, orderedEquals(SolverMethodRegistry.all));
    },
  );

  for (final category in SolverCategory.values) {
    test('category ${category.id} returns its actual registered methods', () {
      expect(
        SolverDiscoveryState(category: category).methods,
        orderedEquals(SolverMethodRegistry.getByCategory(category)),
      );
    });
  }

  test('search matches all terms across method and category metadata', () {
    final state = SolverDiscoveryState(query: 'root bisection');
    expect(state.methods.map((method) => method.id), ['bisection']);
    expect(SolverDiscoveryState(query: '   ').methods.length, 27);
  });
}
