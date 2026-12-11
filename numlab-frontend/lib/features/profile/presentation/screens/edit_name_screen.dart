import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/auth_view_bloc.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/profile/presentation/widgets/profile_menu_row.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class EditNameScreen extends StatelessWidget {
  const EditNameScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthBloc>();
    final state = auth.state;
    return BlocProvider(
      create: (_) => AuthViewBloc(authBloc: auth)
        ..add(
          AuthNameEditStarted(
            state is AuthAuthenticated ? state.user.displayName : '',
          ),
        ),
      child: const _NameEditor(),
    );
  }
}

class _NameEditor extends StatefulWidget {
  const _NameEditor();
  @override
  State<_NameEditor> createState() => _NameEditorState();
}

class _NameEditorState extends State<_NameEditor> {
  late final TextEditingController _controller;
  bool _saved = false;
  bool _discarding = false;
  bool _sessionLost = false;
  String? _owner;
  int _initialRevision = 0;
  ModalRoute<dynamic>? _discardRoute;
  NavigatorState? _discardNavigator;

  void _closeDiscardDialog() {
    final route = _discardRoute;
    final navigator = _discardNavigator;
    _discardRoute = null;
    _discardNavigator = null;
    if (route != null && navigator != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigator.mounted && route.isActive) navigator.removeRoute(route);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    final state = context.read<AuthBloc>().state;
    _owner = state is AuthAuthenticated ? state.user.id : null;
    _initialRevision = state is AuthAuthenticated
        ? state.nameUpdateRevision
        : 0;
    _controller = TextEditingController(
      text: state is AuthAuthenticated ? state.user.displayName : '',
    );
  }

  @override
  void dispose() {
    _closeDiscardDialog();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _leave({bool cancel = false}) async {
    if (_discarding) return;
    final view = context.read<AuthViewBloc>().state;
    if (view.pending != null) return;
    var discard = cancel || !view.nameDirty;
    if (!discard) {
      _discarding = true;
      discard =
          await showAppDialog<bool>(
            context: context,
            builder: (context) {
              _discardRoute = ModalRoute.of(context);
              _discardNavigator = Navigator.of(context);
              return AppDialog(
                title: 'Discard name changes?',
                content: const Text('Your name has not been saved.'),
                actions: [
                  AppButton(
                    label: 'Keep editing',
                    variant: AppButtonVariant.text,
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                  AppButton(
                    label: 'Discard',
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                ],
              );
            },
          ) ??
          false;
      _discarding = false;
    }
    if (!mounted || !discard || _sessionLost) return;
    setState(() => _saved = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_sessionLost) {
        ProfilePage.back(context, AppRoutes.accountInformation);
      }
    });
  }

  @override
  Widget build(BuildContext context) => BlocListener<AuthBloc, AuthState>(
    listener: (context, state) {
      if (state is! AuthAuthenticated || state.user.id != _owner) {
        _closeDiscardDialog();
        setState(() => _sessionLost = true);
        _controller.clear();
        return;
      }
      if (!_sessionLost &&
          !state.isUpdatingName &&
          state.nameUpdateFailure == null &&
          state.nameUpdateRevision > _initialRevision) {
        setState(() => _saved = true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_sessionLost) {
            ProfilePage.back(context, AppRoutes.accountInformation);
          }
        });
      }
    },
    child: BlocBuilder<AuthViewBloc, AuthViewState>(
      builder: (context, view) {
        final auth = context.watch<AuthBloc>().state;
        final pending = auth is AuthAuthenticated && auth.isUpdatingName;
        if (_sessionLost) {
          return const ProfilePage(
            title: 'Edit Name',
            child: AppStatePanel(
              title: 'Session changed',
              message: 'Return to your profile to edit your current account.',
              icon: Icons.person_outline,
            ),
          );
        }
        return PopScope(
          canPop: _saved || (!view.nameDirty && !pending),
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) unawaited(_leave());
          },
          child: Scaffold(
            appBar: AppAppBar(
              title: 'Edit Name',
              leading: AppIconButton(
                tooltip: 'Back',
                icon: Icons.arrow_back,
                onPressed: pending ? null : _leave,
              ),
            ),
            body: SafeArea(
              child: LayoutBuilder(
                builder: (context, bounds) => SingleChildScrollView(
                  padding: AppSpacing.page,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: AppDimensions.sheetWidth,
                        minHeight:
                            (bounds.maxHeight - AppSpacing.md - AppSpacing.md)
                                .clamp(0, double.infinity),
                      ),
                      child: IntrinsicHeight(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AppTextField(
                              key: const Key('edit_name_field'),
                              label: 'Full Name',
                              controller: _controller,
                              enabled: !pending,
                              textInputAction: TextInputAction.done,
                              onChanged: (value) => context
                                  .read<AuthViewBloc>()
                                  .add(AuthNameChanged(value)),
                              errorText: view.nameDraft != view.originalName
                                  ? view.nameError
                                  : null,
                              suffix: AppIconButton(
                                key: const Key('edit_name_clear'),
                                tooltip: 'Clear Full Name',
                                icon: Icons.close,
                                onPressed: pending
                                    ? null
                                    : () {
                                        _controller.clear();
                                        context.read<AuthViewBloc>().add(
                                          const AuthNameCleared(),
                                        );
                                      },
                              ),
                            ),
                            const AppGap(extent: AppSpacing.sm),
                            Text(
                              'This name will be displayed in your profile across NumLab AI.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            if (auth is AuthAuthenticated &&
                                auth.nameUpdateFailure != null) ...[
                              const AppGap(),
                              AppNotice(
                                status: AppStatus.error,
                                message: auth.nameUpdateFailure!.message,
                              ),
                            ],
                            const Spacer(),
                            const AppGap(extent: AppSpacing.lg),
                            AppButton(
                              key: const Key('edit_name_save'),
                              label: 'Save Changes',
                              isLoading: pending,
                              loadingLabel: 'Saving changes',
                              fullWidth: true,
                              onPressed:
                                  !view.nameDirty ||
                                      view.nameError != null ||
                                      pending ||
                                      auth is! AuthAuthenticated
                                  ? null
                                  : () {
                                      FocusScope.of(context).unfocus();
                                      context.read<AuthViewBloc>().add(
                                        AuthViewActionRequested(
                                          AuthNameUpdateRequested(
                                            view.nameDraft.trim(),
                                          ),
                                        ),
                                      );
                                    },
                            ),
                            const AppGap(extent: AppSpacing.sm),
                            AppButton(
                              key: const Key('edit_name_cancel'),
                              label: 'Cancel',
                              variant: AppButtonVariant.outlined,
                              fullWidth: true,
                              onPressed: pending
                                  ? null
                                  : () => _leave(cancel: true),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
