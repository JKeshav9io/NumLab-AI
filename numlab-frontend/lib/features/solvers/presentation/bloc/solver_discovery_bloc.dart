import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';

sealed class SolverDiscoveryEvent extends Equatable {
  const SolverDiscoveryEvent();
}

final class SolverDiscoveryQueryChanged extends SolverDiscoveryEvent {
  const SolverDiscoveryQueryChanged(this.query);
  final String query;
  @override
  List<Object?> get props => [query];
}

final class SolverDiscoveryCategoryChanged extends SolverDiscoveryEvent {
  const SolverDiscoveryCategoryChanged(this.category);
  final SolverCategory? category;
  @override
  List<Object?> get props => [category];
}

final class SolverDiscoveryCleared extends SolverDiscoveryEvent {
  const SolverDiscoveryCleared();
  @override
  List<Object?> get props => [];
}

final class SolverDiscoveryState extends Equatable {
  SolverDiscoveryState({this.query = '', this.category})
    : methods = List.unmodifiable(_filter(query, category));

  final String query;
  final SolverCategory? category;
  final List<SolverMethodConfig> methods;

  static Iterable<SolverMethodConfig> _filter(
    String query,
    SolverCategory? category,
  ) {
    final terms = query
        .toLowerCase()
        .trim()
        .split(RegExp(r'\s+'))
        .where((term) => term.isNotEmpty);
    return SolverMethodRegistry.all.where((method) {
      if (category != null && category != method.category) return false;
      final text =
          '${method.name} ${method.id} ${method.description} ${method.category.displayName}'
              .toLowerCase();
      return terms.every(text.contains);
    });
  }

  @override
  List<Object?> get props => [query, category];
}

/// Local discovery only: no repositories, requests, solver changes or saved state.
class SolverDiscoveryBloc
    extends Bloc<SolverDiscoveryEvent, SolverDiscoveryState> {
  SolverDiscoveryBloc() : super(SolverDiscoveryState()) {
    on<SolverDiscoveryQueryChanged>(
      (event, emit) => emit(
        SolverDiscoveryState(
          query: event.query,
          category: state.category,
        ),
      ),
    );
    on<SolverDiscoveryCategoryChanged>(
      (event, emit) => emit(
        SolverDiscoveryState(
          query: state.query,
          category: event.category,
        ),
      ),
    );
    on<SolverDiscoveryCleared>((event, emit) => emit(SolverDiscoveryState()));
  }
}
