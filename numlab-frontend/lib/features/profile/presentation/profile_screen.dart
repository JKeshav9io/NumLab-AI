import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/auth_view_bloc.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/history/domain/usecases/get_history_runs_use_case.dart';
import 'package:numlab_frontend/features/profile/presentation/bloc/profile_history_bloc.dart';
import 'package:numlab_frontend/features/profile/presentation/widgets/profile_account_card.dart';
import 'package:numlab_frontend/features/profile/presentation/widgets/profile_history_card.dart';
import 'package:numlab_frontend/features/profile/presentation/widgets/profile_menu_row.dart';
import 'package:numlab_frontend/features/profile/presentation/widgets/profile_session_actions.dart';
import 'package:numlab_frontend/injection_container.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    this.getHistoryRunsUseCase,
    super.key = const Key('profile_screen'),
  });
  final GetHistoryRunsUseCase? getHistoryRunsUseCase;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => AuthViewBloc(authBloc: context.read<AuthBloc>()),
    child: _ProfileView(getHistoryRunsUseCase: getHistoryRunsUseCase),
  );
}

class _ProfileView extends StatefulWidget {
  const _ProfileView({this.getHistoryRunsUseCase});
  final GetHistoryRunsUseCase? getHistoryRunsUseCase;
  @override
  State<_ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<_ProfileView> {
  ProfileHistoryBloc? _history;
  String? _historyOwner;

  ProfileHistoryBloc _historyFor(String owner) {
    if (_historyOwner != owner) {
      final old = _history;
      if (old != null) unawaited(old.close());
      _historyOwner = owner;
      final useCase =
          widget.getHistoryRunsUseCase ??
          (sl.isRegistered<GetHistoryRunsUseCase>()
              ? sl<GetHistoryRunsUseCase>()
              : null);
      _history = ProfileHistoryBloc(
        getHistoryRunsUseCase: useCase,
        historyChanges: sl.isRegistered<StreamController<void>>()
            ? sl<StreamController<void>>().stream
            : null,
      )..add(const ProfileHistoryRequested());
    }
    return _history!;
  }

  @override
  void dispose() {
    final history = _history;
    if (history != null) unawaited(history.close());
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final view = context.read<AuthViewBloc>();
    final auth = context.read<AuthBloc>();
    if (view.state.pending != null ||
        auth.state is AuthLoading ||
        auth.state is AuthUnauthenticated) {
      return;
    }
    final done = view.stream.firstWhere((state) => state.pending == null);
    final history = _history;
    final summary = history != null && history.state.available
        ? history.stream
              .firstWhere((state) => !state.loading)
              .then<void>((_) {})
        : Future<void>.value();
    if (history != null) {
      history.add(const ProfileHistoryRequested(force: true));
    }
    view.add(const AuthViewActionRequested(AuthGetCurrentUserRequested()));
    try {
      await Future.wait([done.then<void>((_) {}), summary]);
    } on Object {
      // Disposal/session replacement closes owned streams; no stale UI update.
    }
  }

  Widget _body(AuthState auth, AuthViewState view) {
    if (auth is AuthLoading || view.pending != null) {
      final label =
          (auth is AuthLoading ? auth.message : null) ??
          switch (view.pending) {
            AuthViewOperation.logout => 'Logging out...',
            AuthViewOperation.logoutAll => 'Logging out all sessions...',
            _ => 'Loading profile...',
          };
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppLoadingIndicator(
                key: const Key('profile_loading_indicator'),
                label: label,
              ),
              const AppGap(),
              Text(label, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }
    if (auth is AuthError) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: AppNotice(
          key: const Key('auth_error_banner'),
          status: AppStatus.error,
          title: 'Profile unavailable',
          message: auth.message,
          action: AppButton(
            key: const Key('profile_retry_button'),
            label: 'Retry',
            icon: Icons.refresh,
            onPressed: _refresh,
          ),
        ),
      );
    }
    if (auth is AuthAuthenticated) {
      return RefreshIndicator(
        onRefresh: _refresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          key: ValueKey(auth.user.id),
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppDimensions.sheetWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ProfileAccountCard(user: auth.user),
                  const AppGap(),
                  ProfileHistoryCard(
                    bloc: _historyFor(auth.user.id),
                  ),
                  const AppGap(),
                  for (final entry in [
                    (
                      title: 'Account Information',
                      icon: Icons.person_outline,
                      route: AppRoutes.accountInformation,
                    ),
                    (
                      title: 'Preferences',
                      icon: Icons.settings_outlined,
                      route: AppRoutes.preferences,
                    ),
                    (
                      title: 'Help & Support',
                      icon: Icons.help_outline,
                      route: AppRoutes.help,
                    ),
                    (
                      title: 'About NumLab AI',
                      icon: Icons.info_outline,
                      route: AppRoutes.about,
                    ),
                  ]) ...[
                    ProfileMenuRow(
                      title: entry.title,
                      icon: entry.icon,
                      onTap: GoRouter.maybeOf(context) == null
                          ? null
                          : () => context.push(entry.route),
                    ),
                    const AppGap(extent: AppSpacing.xs),
                  ],
                  const AppGap(extent: AppSpacing.sm),
                  const ProfileSessionActions(),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (auth is AuthUnauthenticated) {
      return Center(
        child: SingleChildScrollView(
          child: AppStatePanel(
            key: const Key('profile_unauthenticated_text'),
            title: 'Your account',
            message: 'Sign in to view your profile.',
            icon: Icons.person_outline,
            action: GoRouter.maybeOf(context) == null
                ? null
                : AppButton(
                    label: 'Login',
                    onPressed: () => context.go(
                      '${AppRoutes.login}?from=${Uri.encodeComponent(AppRoutes.profile)}',
                    ),
                  ),
          ),
        ),
      );
    }
    return const Center(
      child: SingleChildScrollView(
        child: AppStatePanel(
          key: Key('profile_initial_text'),
          title: 'Initializing session...',
          message: 'Checking your current session.',
          icon: Icons.hourglass_top,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<AuthBloc, AuthState>(
    builder: (context, auth) => BlocBuilder<AuthViewBloc, AuthViewState>(
      builder: (context, view) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) context.go(AppRoutes.home);
        },
        child: Scaffold(
          appBar: AppAppBar(
            title: 'Profile',
            leading: AppIconButton(
              key: const Key('profile_back_button'),
              tooltip: 'Back to Home',
              icon: Icons.arrow_back,
              onPressed: () => context.go(AppRoutes.home),
            ),
            actions: [
              AppIconButton(
                key: const Key('profile_settings_button'),
                tooltip: 'Preferences',
                icon: Icons.settings_outlined,
                onPressed: auth is AuthLoading || view.pending != null
                    ? null
                    : GoRouter.maybeOf(context) == null
                    ? null
                    : () => context.push(AppRoutes.preferences),
              ),
            ],
          ),
          body: SafeArea(child: _body(auth, view)),
        ),
      ),
    ),
  );
}
