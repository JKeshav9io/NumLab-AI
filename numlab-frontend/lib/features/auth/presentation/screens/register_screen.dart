import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/auth_view_bloc.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/auth/presentation/widgets/auth_credentials_form.dart';
import 'package:numlab_frontend/features/auth/presentation/widgets/auth_page_layout.dart';

class RegisterScreen extends StatelessWidget {
  const RegisterScreen({super.key = const Key('register_screen')});
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => AuthViewBloc(authBloc: context.read<AuthBloc>()),
    child: const AuthPageLayout(
      registration: true,
      child: AuthCredentialsForm(registration: true),
    ),
  );
}
