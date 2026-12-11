import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';

enum HomeSearchFilter { all, algebra, calculus, numerical, ode }

sealed class HomeSearchEvent extends Equatable {
  const HomeSearchEvent();
  @override
  List<Object?> get props => [];
}

final class HomeSearchActivated extends HomeSearchEvent {
  const HomeSearchActivated();
}

final class HomeSearchCancelled extends HomeSearchEvent {
  const HomeSearchCancelled();
}

final class HomeSearchCleared extends HomeSearchEvent {
  const HomeSearchCleared();
}

final class HomeSearchQueryChanged extends HomeSearchEvent {
  const HomeSearchQueryChanged(this.query);
  final String query;
  @override
  List<Object?> get props => [query];
}

final class HomeSearchFilterSelected extends HomeSearchEvent {
  const HomeSearchFilterSelected(this.filter);
  final HomeSearchFilter filter;
  @override
  List<Object?> get props => [filter];
}

class HomeSearchState extends Equatable {
  const HomeSearchState({
    this.active = false,
    this.query = '',
    this.filter = HomeSearchFilter.all,
  });
  final bool active;
  final String query;
  final HomeSearchFilter filter;
  List<SolverMethodConfig> get methods {
    final terms = query
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((term) => term.isNotEmpty);
    return SolverMethodRegistry.all
        .where((method) {
          final categoryMatches = switch (filter) {
            HomeSearchFilter.all => true,
            HomeSearchFilter.algebra =>
              method.category == SolverCategory.linearAlgebra,
            HomeSearchFilter.calculus => [
              SolverCategory.integration,
              SolverCategory.differentiation,
            ].contains(method.category),
            HomeSearchFilter.numerical => [
              SolverCategory.rootFinding,
              SolverCategory.interpolation,
            ].contains(method.category),
            HomeSearchFilter.ode => method.category == SolverCategory.ode,
          };
          final text =
              '${method.name} ${method.id} ${method.description} ${method.category.displayName}'
                  .toLowerCase();
          return categoryMatches && terms.every(text.contains);
        })
        .toList(growable: false);
  }

  @override
  List<Object?> get props => [active, query, filter];
}

class HomeSearchBloc extends Bloc<HomeSearchEvent, HomeSearchState> {
  HomeSearchBloc() : super(const HomeSearchState()) {
    on<HomeSearchActivated>(
      (event, emit) => emit(
        HomeSearchState(active: true, query: state.query, filter: state.filter),
      ),
    );
    on<HomeSearchCancelled>((event, emit) => emit(const HomeSearchState()));
    on<HomeSearchCleared>(
      (event, emit) =>
          emit(HomeSearchState(active: true, filter: state.filter)),
    );
    on<HomeSearchQueryChanged>(
      (event, emit) => emit(
        HomeSearchState(active: true, query: event.query, filter: state.filter),
      ),
    );
    on<HomeSearchFilterSelected>(
      (event, emit) => emit(
        HomeSearchState(active: true, query: state.query, filter: event.filter),
      ),
    );
  }
}
