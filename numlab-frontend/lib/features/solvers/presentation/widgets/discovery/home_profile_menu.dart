import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/features/auth/domain/entities/user.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/auth_view_bloc.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/profile/domain/entities/profile_preferences.dart';
import 'package:numlab_frontend/features/profile/presentation/bloc/preferences_bloc.dart';
import 'package:numlab_frontend/features/profile/presentation/widgets/profile_session_actions.dart';
import 'package:numlab_frontend/injection_container.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class HomeProfileMenu extends StatelessWidget {
  const HomeProfileMenu({required this.user, super.key});
  final User user;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => AuthViewBloc(authBloc: context.read<AuthBloc>()),
    child: ProfileSessionActions(
      triggerBuilder: (context, logout) {
        Widget menu(ThemePreference preference) => AppActionMenu(
          key: const Key('appbar_profile_button'),
          tooltip: 'Profile menu',
          dismissOn: context.read<AuthBloc>().stream,
          dismissOnChange: GoRouter.maybeOf(context)?.routerDelegate,
          sessionSnapshot: () => context.read<AuthBloc>().state,
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                user.email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            AppMenuAction(
              key: const Key('home_profile_open'),
              label: 'Profile',
              icon: Icons.person_outline,
              onPressed: () => context.go(AppRoutes.profile),
            ),
            AppMenuAction(
              key: const Key('home_profile_settings'),
              label: 'Settings',
              icon: Icons.settings_outlined,
              onPressed: () => context.go(AppRoutes.preferences),
            ),
            AppMenuAction(
              key: const Key('home_profile_theme'),
              label:
                  'Theme: ${switch (preference) {
                    ThemePreference.light => 'Light',
                    ThemePreference.dark => 'Dark',
                    ThemePreference.system => 'System',
                  }}',
              icon: Icons.palette_outlined,
              onPressed: () => context.go(AppRoutes.preferences),
            ),
            AppMenuAction(
              key: const Key('home_profile_logout'),
              label: 'Log Out',
              icon: Icons.logout,
              onPressed: logout,
            ),
          ],
          child: CircleAvatar(
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
            child: Text(
              user.displayName.isEmpty
                  ? '?'
                  : user.displayName.characters.first.toUpperCase(),
            ),
          ),
        );
        return sl.isRegistered<PreferencesBloc>()
            ? BlocBuilder<PreferencesBloc, PreferencesState>(
                bloc: sl<PreferencesBloc>(),
                builder: (context, state) => menu(state.preferences.theme),
              )
            : menu(ThemePreference.system);
      },
    ),
  );
}
