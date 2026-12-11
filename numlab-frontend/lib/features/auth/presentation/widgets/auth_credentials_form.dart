import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/auth_view_bloc.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class AuthCredentialsForm extends StatefulWidget {
  const AuthCredentialsForm({required this.registration, super.key});
  final bool registration;
  @override
  State<AuthCredentialsForm> createState() => _AuthCredentialsFormState();
}

class _AuthCredentialsFormState extends State<AuthCredentialsForm> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  String get _prefix => widget.registration ? 'register' : 'login';

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _submit() {
    if (!mounted) return;
    final view = context.read<AuthViewBloc>();
    if (view.state.pending != null ||
        context.read<AuthBloc>().state is AuthLoading) {
      return;
    }
    if (!(_form.currentState?.validate() ?? false)) {
      (_email.text.trim().isEmpty ? _emailFocus : _passwordFocus)
          .requestFocus();
      return;
    }
    FocusScope.of(context).unfocus();
    view.add(
      AuthViewActionRequested(
        widget.registration
            ? AuthRegisterRequested(
                email: _email.text.trim(),
                password: _password.text,
              )
            : AuthLoginRequested(
                email: _email.text.trim(),
                password: _password.text,
              ),
      ),
    );
  }

  void _switchFlow() {
    final from = GoRouterState.of(context).uri.queryParameters['from'];
    final destination = widget.registration
        ? AppRoutes.login
        : AppRoutes.register;
    context.go(
      from != null && from.isNotEmpty
          ? '$destination?from=${Uri.encodeComponent(from)}'
          : destination,
    );
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<AuthBloc, AuthState>(
    builder: (context, auth) => BlocBuilder<AuthViewBloc, AuthViewState>(
      builder: (context, view) {
        final busy = auth is AuthLoading || view.pending != null;
        final largeText =
            MediaQuery.textScalerOf(context).scale(1) >
            AppDimensions.largeTextThreshold;
        final inheritedTheme = Theme.of(context);
        final fieldTheme = largeText
            ? inheritedTheme.copyWith(
                inputDecorationTheme: inheritedTheme.inputDecorationTheme
                    .copyWith(
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                    ),
              )
            : inheritedTheme;
        return Theme(
          data: fieldTheme,
          child: AutofillGroup(
            onDisposeAction: AutofillContextAction.cancel,
            child: FocusTraversalGroup(
              policy: WidgetOrderTraversalPolicy(),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (auth is AuthError) ...[
                      AppNotice(
                        key: const Key('auth_error_banner'),
                        status: AppStatus.error,
                        message: auth.message,
                      ),
                      const AppGap(),
                    ],
                    AppTextField(
                      key: Key('${_prefix}_email_field'),
                      label: 'Email',
                      hint: 'Enter your email',
                      prefixIcon: largeText ? null : Icons.mail_outline,
                      controller: _email,
                      focusNode: _emailFocus,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.username],
                      enabled: !busy,
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Please enter your email'
                          : null,
                    ),
                    const AppGap(),
                    AppTextField(
                      key: Key('${_prefix}_password_field'),
                      label: 'Password',
                      hint: 'Enter your password',
                      prefixIcon: largeText ? null : Icons.lock_outline,
                      controller: _password,
                      focusNode: _passwordFocus,
                      keyboardType: TextInputType.visiblePassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: widget.registration
                          ? const [AutofillHints.newPassword]
                          : const [AutofillHints.password],
                      enabled: !busy,
                      obscureText: !view.passwordVisible,
                      helperText: widget.registration
                          ? 'Use at least 8 characters, including a digit.'
                          : null,
                      validator: (value) => value == null || value.isEmpty
                          ? 'Please enter your password'
                          : null,
                      onSubmitted: (_) => _submit(),
                      suffix: AppIconButton(
                        key: Key('${_prefix}_password_visibility'),
                        icon: view.passwordVisible
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        tooltip: view.passwordVisible
                            ? 'Hide password'
                            : 'Show password',
                        onPressed: busy
                            ? null
                            : () => context.read<AuthViewBloc>().add(
                                const AuthPasswordVisibilityToggled(),
                              ),
                      ),
                    ),
                    const AppGap(extent: AppSpacing.lg),
                    if (busy) ...[
                      Center(
                        child: AppLoadingIndicator(
                          key: Key('${_prefix}_loading_indicator'),
                          label: widget.registration
                              ? 'Creating account...'
                              : 'Logging in...',
                        ),
                      ),
                      const AppGap(extent: AppSpacing.sm),
                    ],
                    AppButton(
                      key: Key('${_prefix}_submit_button'),
                      label: busy
                          ? (widget.registration
                                ? 'Creating account...'
                                : 'Logging in...')
                          : (widget.registration ? 'Register' : 'Login'),
                      icon: Icons.arrow_forward,
                      onPressed: busy ? null : _submit,
                      fullWidth: true,
                    ),
                    const AppGap(extent: AppSpacing.sm),
                    AppButton(
                      key: Key(
                        widget.registration
                            ? 'register_to_login_button'
                            : 'login_to_register_button',
                      ),
                      variant: AppButtonVariant.text,
                      label: widget.registration
                          ? 'Already have an account? Login'
                          : "Don't have an account? Register",
                      onPressed: busy ? null : _switchFlow,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
