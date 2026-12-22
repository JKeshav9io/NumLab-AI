import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/home_search_bloc.dart';

void main() {
  Future<void> send(HomeSearchBloc bloc, HomeSearchEvent event) async {
    bloc.add(event);
    await Future<void>.delayed(Duration.zero);
  }

  test('filter groups expose exactly the real registry categories', () async {
    final bloc = HomeSearchBloc();
    addTearDown(bloc.close);
    final groups = {
      HomeSearchFilter.all: SolverCategory.values.toSet(),
      HomeSearchFilter.algebra: {SolverCategory.linearAlgebra},
      HomeSearchFilter.calculus: {
        SolverCategory.integration,
        SolverCategory.differentiation,
      },
      HomeSearchFilter.numerical: {
        SolverCategory.rootFinding,
        SolverCategory.interpolation,
      },
      HomeSearchFilter.ode: {SolverCategory.ode},
    };
    for (final entry in groups.entries) {
      await send(bloc, HomeSearchFilterSelected(entry.key));
      expect(bloc.state.active, isTrue);
      expect(
        bloc.state.methods.map((method) => method.category).toSet(),
        entry.value,
      );
      expect(
        bloc.state.methods.map((method) => method.id).toSet(),
        SolverMethodRegistry.all
            .where((method) => entry.value.contains(method.category))
            .map((method) => method.id)
            .toSet(),
      );
    }
  });
  test(
    'query intersects filters, handles whitespace/case and has real no-results',
    () async {
      final bloc = HomeSearchBloc();
      addTearDown(bloc.close);
      await send(bloc, const HomeSearchQueryChanged('  GAUSS   LEGENDRE '));
      expect(bloc.state.methods.single.id, 'gauss-legendre');
      await send(
        bloc,
        const HomeSearchFilterSelected(HomeSearchFilter.algebra),
      );
      expect(bloc.state.methods, isEmpty);
      await send(
        bloc,
        const HomeSearchFilterSelected(HomeSearchFilter.calculus),
      );
      expect(bloc.state.methods.single.id, 'gauss-legendre');
      await send(bloc, const HomeSearchQueryChanged('does-not-exist'));
      expect(bloc.state.methods, isEmpty);
    },
  );
  test('clear preserves chip; cancel resets query/filter/activation', () async {
    final bloc = HomeSearchBloc();
    addTearDown(bloc.close);
    await send(bloc, const HomeSearchActivated());
    await send(bloc, const HomeSearchFilterSelected(HomeSearchFilter.ode));
    await send(bloc, const HomeSearchQueryChanged('euler'));
    expect(bloc.state.methods.single.id, 'euler');
    await send(bloc, const HomeSearchCleared());
    expect(bloc.state.query, isEmpty);
    expect(bloc.state.filter, HomeSearchFilter.ode);
    await send(bloc, const HomeSearchCancelled());
    expect(bloc.state, const HomeSearchState());
    expect(bloc.state.methods, hasLength(SolverMethodRegistry.all.length));
  });
}
