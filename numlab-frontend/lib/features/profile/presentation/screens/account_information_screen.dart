import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/auth_view_bloc.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/profile/presentation/widgets/profile_account_card.dart';
import 'package:numlab_frontend/features/profile/presentation/widgets/profile_menu_row.dart';
import 'package:numlab_frontend/features/profile/presentation/widgets/profile_session_actions.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class AccountInformationScreen extends StatelessWidget {
  const AccountInformationScreen({super.key});
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => AuthViewBloc(authBloc: context.read<AuthBloc>()),
    child: BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final view = context.watch<AuthViewBloc>().state;
        return ProfilePage(
          title: 'Account Information',
          actions: const [ProfileSessionActions(overflow: true)],
          child: view.pending == AuthViewOperation.logoutAll
              ? const Center(
                  child: AppLoadingIndicator(
                    key: Key('profile_loading_indicator'),
                    label: 'Logging out all sessions...',
                  ),
                )
              : state is! AuthAuthenticated
              ? const AppStatePanel(
                  title: 'Account unavailable',
                  message: 'Please return to your profile.',
                  icon: Icons.person_outline,
                )
              : ListView(
                  padding: AppSpacing.page,
                  children: [
                    Center(child: ProfileAvatar(user: state.user)),
                    const AppGap(extent: AppSpacing.lg),
                    _AccountField(
                      label: 'Full Name',
                      value: state.user.displayName,
                      icon: Icons.person_outline,
                      trailing: AppIconButton(
                        key: const Key('account_edit_name'),
                        tooltip: 'Edit Full Name',
                        icon: Icons.edit_outlined,
                        onPressed: () => context.push(AppRoutes.editName),
                      ),
                    ),
                    const AppGap(extent: AppSpacing.sm),
                    _AccountField(
                      key: const Key('account_email'),
                      label: 'Email',
                      value: state.user.email,
                      icon: Icons.mail_outline,
                      helper: 'Email cannot be changed',
                      trailing: const Icon(
                        Icons.lock_outline,
                        size: AppDimensions.icon,
                      ),
                    ),
                    const AppGap(extent: AppSpacing.sm),
                    _AccountField(
                      key: const Key('account_member_since'),
                      label: 'Member Since',
                      value: MaterialLocalizations.of(
                        context,
                      ).formatFullDate(state.user.createdAt.toLocal()),
                      icon: Icons.calendar_today_outlined,
                    ),
                  ],
                ),
        );
      },
    ),
  );
}

class _AccountField extends StatelessWidget {
  const _AccountField({
    required this.label,
    required this.value,
    required this.icon,
    this.trailing,
    this.helper,
    super.key,
  });
  final String label;
  final String value;
  final IconData icon;
  final Widget? trailing;
  final String? helper;
  @override
  Widget build(BuildContext context) => AppCard(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: AppDimensions.icon),
        const AppGap(axis: Axis.horizontal),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.labelLarge),
              const AppGap(extent: AppSpacing.xs),
              SelectableText(
                value,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              if (helper != null) ...[
                const AppGap(extent: AppSpacing.sm),
                Text(helper!, style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[
          const AppGap(axis: Axis.horizontal, extent: AppSpacing.sm),
          trailing!,
        ],
      ],
    ),
  );
}
