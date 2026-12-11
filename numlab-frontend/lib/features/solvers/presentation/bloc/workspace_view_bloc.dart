import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum WorkspaceView { input, results, graph, ai }

sealed class WorkspaceViewEvent extends Equatable {
  const WorkspaceViewEvent();
}

final class WorkspaceViewSelected extends WorkspaceViewEvent {
  const WorkspaceViewSelected(this.view);
  final WorkspaceView view;
  @override
  List<Object> get props => [view];
}

final class WorkspaceResultChanged extends WorkspaceViewEvent {
  const WorkspaceResultChanged({required this.available});
  final bool available;
  @override
  List<Object> get props => [available];
}

final class WorkspaceViewState extends Equatable {
  const WorkspaceViewState({
    this.selected = WorkspaceView.input,
    this.visited = const {WorkspaceView.input},
  });
  final WorkspaceView selected;
  final Set<WorkspaceView> visited;
  @override
  List<Object> get props => [selected, visited];
}

/// Route-local presentation selection. Never executes solvers or explanations.
class WorkspaceViewBloc extends Bloc<WorkspaceViewEvent, WorkspaceViewState> {
  WorkspaceViewBloc() : super(const WorkspaceViewState()) {
    on<WorkspaceViewSelected>((event, emit) {
      emit(
        WorkspaceViewState(
          selected: event.view,
          visited: Set.unmodifiable({...state.visited, event.view}),
        ),
      );
    });
    on<WorkspaceResultChanged>((event, emit) {
      emit(
        event.available
            ? const WorkspaceViewState(
                selected: WorkspaceView.results,
                visited: {WorkspaceView.input, WorkspaceView.results},
              )
            : const WorkspaceViewState(),
      );
    });
  }
}
