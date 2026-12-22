import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/profile/presentation/bloc/preferences_bloc.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/injection_container.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

abstract final class HomeActions {
  static String get solveLocation {
    final preferred = sl.isRegistered<PreferencesBloc>()
        ? sl<PreferencesBloc>().state.preferences.defaultMethodId
        : null;
    final method = preferred == null
        ? null
        : SolverMethodRegistry.getById(preferred);
    return method == null
        ? AppRoutes.explorer
        : AppRoutes.workspace(method.category.id, method.id);
  }
}

class HomeCreateMenu extends StatelessWidget {
  const HomeCreateMenu({this.router, super.key});
  final GoRouter? router;
  @override
  Widget build(BuildContext context) {
    final routes = router ?? GoRouter.of(context);
    final colors = Theme.of(context).colorScheme;
    return AppActionMenu(
      key: const Key('home_create_menu'),
      tooltip: 'Create',
      navigatorContextBuilder: () =>
          routes.routerDelegate.navigatorKey.currentContext,
      dismissOn: context.read<AuthBloc>().stream,
      dismissOnChange: routes.routerDelegate,
      sessionSnapshot: () => context.read<AuthBloc>().state,
      triggerBuilder: (context, open, focus) => FloatingActionButton(
        focusNode: focus,
        key: const Key('home_create_button'),
        heroTag: null,
        shape: const CircleBorder(),
        tooltip: 'Create',
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        onPressed: open,
        child: const Icon(Icons.add),
      ),
      actions: [
        AppMenuAction(
          key: const Key('create_solve'),
          label: 'Solve Problem',
          icon: Icons.functions,
          onPressed: () => routes.go(HomeActions.solveLocation),
        ),
        AppMenuAction(
          key: const Key('create_explore'),
          label: 'Explore Solvers',
          icon: Icons.grid_view,
          onPressed: () => routes.go(AppRoutes.explorer),
        ),
        AppMenuAction(
          key: const Key('create_history'),
          label: 'View History',
          icon: Icons.history,
          onPressed: () => routes.go(AppRoutes.history),
        ),
      ],
    );
  }
}
