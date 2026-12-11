import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/theme/app_theme.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/profile/domain/entities/profile_preferences.dart';
import 'package:numlab_frontend/features/profile/presentation/bloc/preferences_bloc.dart';
import 'package:numlab_frontend/injection_container.dart';
import 'package:numlab_frontend/presentation/shell/app_shell.dart';

/// Root application widget configured with GoRouter, AuthBloc, and centralized themes.
class NumLabApp extends StatelessWidget {
  const NumLabApp({super.key});

  @override
  Widget build(BuildContext context) {
    final appRouter = sl<AppRouter>();

    Widget application(ThemeMode mode) => MaterialApp.router(
      title: 'NumLab AI',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: mode,
      routerConfig: appRouter.router,
      builder: (context, child) => Overlay.wrap(
        child: AppShell(
          router: appRouter.router,
          onHistoryRefresh: sl.isRegistered<StreamController<void>>()
              ? () => sl<StreamController<void>>().add(null)
              : null,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
    final preferences = sl.isRegistered<PreferencesBloc>()
        ? sl<PreferencesBloc>()
        : null;
    return BlocProvider<AuthBloc>.value(
      value: sl<AuthBloc>(),
      child: preferences == null
          ? application(ThemeMode.system)
          : BlocProvider.value(
              value: preferences,
              child: BlocBuilder<PreferencesBloc, PreferencesState>(
                buildWhen: (before, after) =>
                    before.preferences.theme != after.preferences.theme,
                builder: (context, state) =>
                    application(switch (state.preferences.theme) {
                      ThemePreference.light => ThemeMode.light,
                      ThemePreference.dark => ThemeMode.dark,
                      ThemePreference.system => ThemeMode.system,
                    }),
              ),
            ),
    );
  }
}
