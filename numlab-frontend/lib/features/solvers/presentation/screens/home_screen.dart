import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/solver_discovery_bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/discovery/home_dashboard.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/discovery/solver_explorer_view.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Home and registry-backed discovery share the existing Home route.
class HomeScreen extends StatelessWidget {
  const HomeScreen({this.showExplorer = false, super.key});

  final bool showExplorer;

  @override
  Widget build(BuildContext context) => ScaffoldMessenger(
    child: Scaffold(
      key: const Key('home_screen'),
      appBar: showExplorer
          ? AppAppBar(
              title: 'Explore Solvers',
              actions: [
                BlocSelector<AuthBloc, AuthState, bool>(
                  selector: (state) => state is AuthAuthenticated,
                  builder: (context, authenticated) => authenticated
                      ? AppIconButton(
                          key: const Key('appbar_profile_button'),
                          tooltip: 'Profile',
                          icon: Icons.person_outline,
                          onPressed: () => context.go(AppRoutes.profile),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            )
          : null,
      body: SafeArea(
        child: showExplorer
            ? BlocProvider(
                create: (_) => SolverDiscoveryBloc(),
                child: const SolverExplorerView(),
              )
            : const HomeDashboard(),
      ),
    ),
  );
}
