import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/layout/app_layout.dart';
import 'package:numlab_frontend/presentation/shell/app_destination.dart';
import 'package:numlab_frontend/presentation/shell/app_shell_navigation.dart';

/// Visual chrome around the existing router, with no additional Navigator,
/// retained branches, providers, or caches.
class AppShell extends StatefulWidget {
  const AppShell({
    required this.router,
    required this.child,
    this.onHistoryRefresh,
    super.key,
  });

  final GoRouter router;
  final Widget child;
  final VoidCallback? onHistoryRefresh;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  bool _refreshScheduled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.router.routerDelegate.addListener(_routeChanged);
  }

  @override
  void didUpdateWidget(AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.router != widget.router) {
      oldWidget.router.routerDelegate.removeListener(_routeChanged);
      widget.router.routerDelegate.addListener(_routeChanged);
    }
  }

  void _routeChanged() {
    if (_refreshScheduled) return;
    // Router restoration can notify while its child is being mounted.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      _refreshScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _refreshScheduled = false;
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.router.routerDelegate.removeListener(_routeChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.onHistoryRefresh?.call();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final destination = AppDestination.fromUri(
        widget.router.routerDelegate.currentConfiguration.uri,
      );
      final rail =
          destination != null &&
          constraints.maxWidth >= AppLayout.navigationBreakpoint;
      final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
      void navigate(AppDestination next) {
        // Reselecting a parent must not pop a child or reset a workspace.
        if (next != destination) widget.router.go(next.location);
      }

      return Scaffold(
        key: const Key('application_shell'),
        // The feature Scaffold handles keyboard resizing, once.
        resizeToAvoidBottomInset: false,
        body: Row(
          children: [
            SizedBox(
              width: rail ? AppLayout.railWidth : 0,
              child: rail
                  ? AppShellNavigation(
                      destination: destination,
                      rail: true,
                      onSelected: navigate,
                    )
                  : null,
            ),
            // Keep this exact ancestry across breakpoints and chrome visibility.
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppLayout.contentWidth,
                  ),
                  child: widget.child,
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: !rail && destination != null && !keyboardOpen
            ? AppShellNavigation(
                destination: destination,
                router: widget.router,
                onSelected: navigate,
              )
            : null,
      );
    },
  );
}
