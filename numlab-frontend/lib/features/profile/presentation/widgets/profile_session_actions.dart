import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/auth_view_bloc.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Existing confirmation ownership, shared by Profile and Account overflow.
class ProfileSessionActions extends StatefulWidget {
  const ProfileSessionActions({
    this.overflow = false,
    this.triggerBuilder,
    super.key,
  });
  final bool overflow;
  final Widget Function(BuildContext, VoidCallback?)? triggerBuilder;
  @override
  State<ProfileSessionActions> createState() => _ProfileSessionActionsState();
}

class _ProfileSessionActionsState extends State<ProfileSessionActions> {
  bool _dialogOpen = false;
  ModalRoute<dynamic>? _dialogRoute;
  NavigatorState? _dialogNavigator;
  @override
  void dispose() {
    final route = _dialogRoute;
    final navigator = _dialogNavigator;
    if (route != null && navigator != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigator.mounted && route.isActive) navigator.removeRoute(route);
      });
    }
    super.dispose();
  }

  Future<void> _confirmLogout({required bool all}) async {
    if (!mounted) return;
    final auth = context.read<AuthBloc>();
    final view = context.read<AuthViewBloc>();
    final before = auth.state;
    if (_dialogOpen ||
        view.state.pending != null ||
        before is! AuthAuthenticated) {
      return;
    }
    _dialogOpen = true;
    var answered = false;
    var ownershipLost = false;
    try {
      final confirmed = await showAppDialog<bool>(
        context: context,
        builder: (dialogContext) {
          _dialogRoute = ModalRoute.of(dialogContext);
          _dialogNavigator = Navigator.of(dialogContext);
          void finish({required bool confirmed}) {
            if (answered ||
                !dialogContext.mounted ||
                !(ModalRoute.of(dialogContext)?.isCurrent ?? false)) {
              return;
            }
            answered = true;
            Navigator.of(dialogContext).pop(confirmed);
          }

          return BlocListener<AuthBloc, AuthState>(
            bloc: auth,
            listener: (context, state) {
              if (state is! AuthAuthenticated ||
                  state.user.id != before.user.id) {
                ownershipLost = true;
                if (ModalRoute.of(context)?.isCurrent ?? false) {
                  finish(confirmed: false);
                }
              }
            },
            child: AppDialog(
              title: all ? 'Logout all sessions?' : 'Logout?',
              content: Text(
                all
                    ? 'Confirm logging out all sessions, including this device.'
                    : 'Log out of your current session on this device?',
              ),
              actions: [
                AppButton(
                  key: const Key('profile_logout_cancel'),
                  label: 'Cancel',
                  variant: AppButtonVariant.text,
                  onPressed: () => finish(confirmed: false),
                ),
                AppButton(
                  key: const Key('profile_logout_confirm'),
                  label: 'Logout',
                  variant: AppButtonVariant.destructive,
                  onPressed: () => finish(confirmed: true),
                ),
              ],
            ),
          );
        },
      );
      if (!mounted || confirmed != true || view.isClosed || ownershipLost) {
        return;
      }
      final current = auth.state;
      if (current is! AuthAuthenticated ||
          current.user.id != before.user.id ||
          !identical(current, before)) {
        return;
      }
      view.add(
        AuthViewActionRequested(
          all ? const AuthLogoutAllRequested() : const AuthLogoutRequested(),
        ),
      );
    } finally {
      _dialogOpen = false;
      _dialogRoute = null;
      _dialogNavigator = null;
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<AuthViewBloc, AuthViewState>(
        builder: (context, view) {
          final auth = context.watch<AuthBloc>().state;
          final enabled =
              view.pending == null &&
              auth is AuthAuthenticated &&
              !auth.isUpdatingName;
          if (widget.triggerBuilder != null) {
            return widget.triggerBuilder!(
              context,
              enabled ? () => _confirmLogout(all: false) : null,
            );
          }
          return widget.overflow
              ? PopupMenuButton<bool>(
                  key: const Key('account_settings_menu'),
                  tooltip: 'Account actions',
                  enabled: enabled,
                  onSelected: (_) => _confirmLogout(all: true),
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      key: Key('profile_logout_all_button'),
                      value: true,
                      child: Text('Logout All Sessions'),
                    ),
                  ],
                )
              : AppButton(
                  key: const Key('profile_logout_button'),
                  label: 'Log Out',
                  icon: Icons.logout,
                  variant: AppButtonVariant.destructiveOutlined,
                  fullWidth: true,
                  onPressed: enabled ? () => _confirmLogout(all: false) : null,
                );
        },
      );
}
