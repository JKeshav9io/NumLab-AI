import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/history/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/home_search_bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/discovery/home_actions.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/discovery/home_profile_menu.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/discovery/home_recent.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/discovery/home_search_view.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/discovery/home_skeleton.dart';
import 'package:numlab_frontend/injection_container.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Home owns its history reader; protected data never outlives its auth owner.
class HomeDashboard extends StatefulWidget {
  const HomeDashboard({super.key});

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard>
    with WidgetsBindingObserver {
  AuthBloc? _auth;
  bool _visible = true;
  StreamSubscription<AuthState>? _subscription;
  HistoryBloc? _history;
  AuthState _state = const AuthInitial();
  String? _owner;
  final _search = HomeSearchBloc();
  StreamSubscription<HistoryState>? _historyFeedback;
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _feedback;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.read<AuthBloc>();
    _visible = ModalRoute.isCurrentOf(context) ?? true;
    if (identical(auth, _auth)) {
      if (_visible && _history == null) _accept(auth.state);
      return;
    }
    unawaited(_subscription?.cancel());
    _release();
    _auth = auth;
    _accept(auth.state);
    _subscription = auth.stream.listen((state) {
      if (mounted) setState(() => _accept(state));
    });
  }

  ScaffoldMessengerState? _messenger;
  void _dismissFeedback() {
    if (_feedback != null && (_messenger?.mounted ?? false)) {
      _messenger!.removeCurrentSnackBar();
    }
    _feedback = null;
  }

  void _release({bool disposing = false}) {
    if (disposing) {
      final messenger = _messenger;
      if (_feedback != null && messenger != null) {
        // Scaffold registrations are stable after this subtree finishes unmounting.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (messenger.mounted) messenger.removeCurrentSnackBar();
        });
      }
      _feedback = null;
    } else {
      _dismissFeedback();
    }
    unawaited(_historyFeedback?.cancel());
    _historyFeedback = null;
    final old = _history;
    _history = null;
    _owner = null;
    if (old != null) unawaited(old.close());
  }

  void _accept(AuthState state) {
    if (!identical(state, _state)) {
      _search.add(const HomeSearchCancelled());
      _dismissFeedback();
    }
    final owner = state is AuthAuthenticated ? state.user.id : null;
    if (owner != _owner) _release();
    _state = state;
    _owner = owner;
    if (_visible &&
        owner != null &&
        _history == null &&
        sl.isRegistered<HistoryBloc>()) {
      final reader = sl<HistoryBloc>();
      _history = reader;
      _historyFeedback = reader.stream.listen((state) {
        if (!mounted || !identical(reader, _history)) return;
        setState(() {});
        if (state is HistoryError && state.currentRuns.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || !identical(reader, _history)) return;
            _dismissFeedback();
            _messenger = ScaffoldMessenger.of(context);
            final feedback = _messenger!.showSnackBar(
              appFeedbackSnackBar(
                context,
                status: AppStatus.error,
                message: state.message,
              ),
            );
            _feedback = feedback;
            unawaited(
              feedback.closed.then((_) {
                if (identical(_feedback, feedback)) _feedback = null;
              }),
            );
          });
        }
      });
      reader.add(const HistoryLoadRequested());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_visible && state == AppLifecycleState.resumed) {
      _history?.add(const HistoryRefreshRequested(force: true));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_subscription?.cancel());
    _release(disposing: true);
    unawaited(_search.close());
    super.dispose();
  }

  void _solve() => context.go(HomeActions.solveLocation);

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: _search,
    child: BlocBuilder<HomeSearchBloc, HomeSearchState>(
      bloc: _search,
      builder: (context, search) {
        final theme = Theme.of(context);
        final user = _state is AuthAuthenticated
            ? (_state as AuthAuthenticated).user
            : null;
        final history = _history;
        final historyState = history?.state;
        final loading =
            user != null &&
            history != null &&
            (historyState is HistoryInitial || historyState is HistoryLoading);
        final initialError =
            historyState is HistoryError && historyState.currentRuns.isEmpty
            ? historyState
            : null;
        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.hasBoundedWidth &&
                constraints.maxWidth <
                    AppDimensions.touchTarget + AppSpacing.page.horizontal) {
              return const SizedBox.shrink();
            }
            final scroll = SingleChildScrollView(
              key: const Key('home_scroll_view'),
              padding: AppSpacing.page,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ExcludeSemantics(
                        child: Text(
                          'N',
                          style: theme.textTheme.headlineLarge?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                      const AppGap(
                        axis: Axis.horizontal,
                        extent: AppSpacing.sm,
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: AppBrand(compact: true),
                            ),
                            Text(
                              'Numerical Mathematics Made Simple',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (user != null)
                        HomeProfileMenu(key: ValueKey(user.id), user: user),
                    ],
                  ),
                  const AppGap(),
                  if (search.active)
                    const HomeSearchView()
                  else if (loading)
                    const HomeSkeleton()
                  else if (initialError != null)
                    AppStatePanel(
                      key: const Key('home_initial_error'),
                      title: initialError.failure is NetworkFailure
                          ? 'No internet connection'
                          : 'Could not load recent calculations',
                      message: initialError.message,
                      status: AppStatus.error,
                      icon: initialError.failure is NetworkFailure
                          ? Icons.wifi_off
                          : Icons.error_outline,
                      action: AppButton(
                        label: 'Retry',
                        onPressed: () =>
                            history!.add(const HistoryRefreshRequested()),
                      ),
                    )
                  else ...[
                    AppWaveBackground(
                      child: Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.lg),
                        child: AppCard(
                          key: const Key('home_hero'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user == null
                                    ? 'Welcome to NumLab AI'
                                    : 'Hi ${user.displayName},',
                                key: const Key('home_greeting'),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium,
                              ),
                              const AppGap(extent: AppSpacing.xs),
                              Semantics(
                                header: true,
                                child: Text(
                                  'Solve • Learn • Visualize',
                                  style: theme.textTheme.headlineSmall,
                                ),
                              ),
                              const AppGap(extent: AppSpacing.sm),
                              Text(
                                'Accurate numerical solutions with explanations and interactive graphs.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const AppGap(),
                              AppCard(
                                key: const Key('home_search_button'),
                                padding: AppSpacing.control,
                                onTap: () =>
                                    _search.add(const HomeSearchActivated()),
                                child: Row(
                                  children: [
                                    const Icon(Icons.search),
                                    const AppGap(
                                      axis: Axis.horizontal,
                                      extent: AppSpacing.sm,
                                    ),
                                    Expanded(
                                      child: Text(
                                        'Search methods, equations or topics...',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ),
                                    const Icon(Icons.arrow_forward),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const AppGap(),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final vertical =
                            MediaQuery.textScalerOf(context).scale(1) >=
                            AppDimensions.largeTextThreshold;
                        final actions = [
                          (
                            key: 'home_solve_button',
                            label: 'Solve Problem',
                            icon: Icons.functions,
                            action: _solve,
                          ),
                          (
                            key: 'home_explore_button',
                            label: 'Explore Solvers',
                            icon: Icons.grid_view,
                            action: () => context.go(AppRoutes.explorer),
                          ),
                          (
                            key: 'home_history_button',
                            label: 'View History',
                            icon: Icons.history,
                            action: () => context.go(AppRoutes.history),
                          ),
                        ];
                        return Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            for (final item in actions)
                              SizedBox(
                                width: vertical
                                    ? constraints.maxWidth
                                    : (constraints.maxWidth -
                                              AppSpacing.sm * 2) /
                                          3,
                                child: AppCard(
                                  key: Key(item.key),
                                  padding: AppSpacing.control,
                                  onTap: item.action,
                                  child: Column(
                                    children: [
                                      Icon(
                                        item.icon,
                                        color: theme.colorScheme.primary,
                                      ),
                                      const AppGap(extent: AppSpacing.sm),
                                      Semantics(
                                        label: item.label,
                                        child: ExcludeSemantics(
                                          child: Text(
                                            item.label.replaceFirst(' ', '\n'),
                                            textAlign: TextAlign.center,
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.labelMedium,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    const AppGap(extent: AppSpacing.lg),
                    Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              'Recently Used',
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                        ),
                        if (user != null)
                          AppButton(
                            label: 'See All',
                            variant: AppButtonVariant.text,
                            onPressed: () => context.go(AppRoutes.history),
                          ),
                      ],
                    ),
                    const AppGap(extent: AppSpacing.sm),
                    if (user == null)
                      AppStatePanel(
                        title: 'Your calculations, together',
                        message: 'Sign in to see your recent calculations.',
                        icon: Icons.history,
                        action: AppButton(
                          key: const Key('home_login_button'),
                          label: 'Sign in',
                          onPressed: () => context.go(AppRoutes.login),
                        ),
                      )
                    else if (history != null)
                      BlocProvider.value(
                        value: history,
                        child: const HomeRecent(),
                      )
                    else
                      const AppStatePanel(
                        title: 'History unavailable',
                        message: 'Your history service is not available.',
                      ),
                  ],
                ],
              ),
            );
            final bounded = constraints.hasBoundedWidth
                ? scroll
                : SizedBox(
                    width: MediaQuery.sizeOf(context).width,
                    child: scroll,
                  );
            return PopScope(
              canPop: !search.active,
              onPopInvokedWithResult: (didPop, result) {
                if (!didPop && search.active) {
                  FocusScope.of(context).unfocus();
                  _search.add(const HomeSearchCancelled());
                }
              },
              child: bounded,
            );
          },
        );
      },
    ),
  );
}
