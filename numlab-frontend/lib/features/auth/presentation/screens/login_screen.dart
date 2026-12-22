import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/auth_view_bloc.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/auth/presentation/widgets/auth_credentials_form.dart';
import 'package:numlab_frontend/features/auth/presentation/widgets/auth_page_layout.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key = const Key('login_screen')});
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => AuthViewBloc(authBloc: context.read<AuthBloc>()),
    child: const AuthPageLayout(
      registration: false,
      child: AuthCredentialsForm(registration: false),
    ),
  );
}
