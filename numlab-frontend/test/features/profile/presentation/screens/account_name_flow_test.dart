import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/auth/domain/entities/user.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

import '../../../../support/phase_six_support.dart';

void main() {
  Future<(PhaseSixAuthFixture, AppRouter)> launch(
    WidgetTester tester, {
    bool dark = false,
  }) async {
    final fixture = PhaseSixAuthFixture();
    final ready = fixture.bloc.stream.firstWhere((s) => s is AuthAuthenticated);
    fixture.bloc.add(
      const AuthLoginRequested(
        email: 'student@example.com',
        password: 'test-only',
      ),
    );
    await ready;
    final router = AppRouter(
      authBloc: fixture.bloc,
      initialLocation: AppRoutes.accountInformation,
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
      await fixture.bloc.close();
    });
    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: fixture.bloc,
        child: MaterialApp.router(
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
          routerConfig: router.router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (fixture, router);
  }

  for (final dark in [false, true]) {
    testWidgets(
      'account name save updates both identity views and survives refresh ($dark)',
      (tester) async {
        final (fixture, router) = await launch(tester, dark: dark);
        expect(find.text('Full Name'), findsOneWidget);
        expect(find.text('Email cannot be changed'), findsOneWidget);
        expect(find.text('Member Since'), findsOneWidget);
        await phaseSixTap(tester, 'account_edit_name');
        await tester.pumpAndSettle();
        expect(
          find.text(
            'This name will be displayed in your profile across NumLab AI.',
          ),
          findsOneWidget,
        );
        expect(
          tester
              .widget<AppButton>(find.byKey(const Key('edit_name_save')))
              .onPressed,
          isNull,
        );
        await tester.enterText(find.byType(TextFormField), "  李 O'Neil  ");
        await tester.pump();
        await phaseSixTap(tester, 'edit_name_save');
        await tester.pumpAndSettle();
        expect(fixture.nameInputs, ["李 O'Neil"]);
        expect(find.text('Account Information'), findsOneWidget);
        expect(find.text("李 O'Neil"), findsOneWidget);
        router.router.go(AppRoutes.profile);
        await tester.pumpAndSettle();
        expect(find.text("李 O'Neil"), findsOneWidget);
        final refreshed = fixture.bloc.stream.firstWhere(
          (s) => s is AuthAuthenticated,
        );
        fixture.bloc.add(const AuthGetCurrentUserRequested());
        await refreshed;
        await tester.pumpAndSettle();
        expect(find.text("李 O'Neil"), findsOneWidget);
      },
    );
  }

  testWidgets(
    'clear/invalid/Cancel writes nothing; failure retains draft and retry works',
    (tester) async {
      final (fixture, _) = await launch(tester);
      await phaseSixTap(tester, 'account_edit_name');
      await tester.pumpAndSettle();
      await phaseSixTap(tester, 'edit_name_clear');
      await tester.pump();
      expect(
        tester
            .widget<AppButton>(find.byKey(const Key('edit_name_save')))
            .onPressed,
        isNull,
      );
      await tester.enterText(
        find.byType(TextFormField),
        'a'.padRight(101, 'a'),
      );
      await tester.pump();
      expect(find.text('Use 100 characters or fewer.'), findsOneWidget);
      expect(
        tester
            .widget<AppButton>(find.byKey(const Key('edit_name_save')))
            .onPressed,
        isNull,
      );
      await phaseSixTap(tester, 'edit_name_cancel');
      await tester.pumpAndSettle();
      expect(fixture.nameInputs, isEmpty);
      await phaseSixTap(tester, 'account_edit_name');
      await tester.pumpAndSettle();
      fixture.nameHandler = (_) async =>
          const Left(NetworkFailure(message: 'Offline. Retry your name.'));
      await tester.enterText(find.byType(TextFormField), 'Ada');
      await tester.pump();
      await phaseSixTap(tester, 'edit_name_save');
      await tester.pumpAndSettle();
      expect(find.text('Offline. Retry your name.'), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        'Ada',
      );
      expect(fixture.bloc.state, isA<AuthAuthenticated>());
      fixture.nameHandler = null;
      await phaseSixTap(tester, 'edit_name_save');
      await tester.pumpAndSettle();
      expect(find.text('Account Information'), findsOneWidget);
      expect(find.text('Ada'), findsOneWidget);
    },
  );

  testWidgets(
    'pending Save is single-flight and session replacement abandons its editor',
    (tester) async {
      final (fixture, _) = await launch(tester);
      await phaseSixTap(tester, 'account_edit_name');
      await tester.pumpAndSettle();
      final pending = Completer<Either<Failure, User>>();
      fixture.nameHandler = (_) => pending.future;
      await tester.enterText(find.byType(TextFormField), 'Ada');
      await tester.pump();
      final save = tester
          .widget<AppButton>(find.byKey(const Key('edit_name_save')))
          .onPressed!;
      save();
      save();
      await tester.pump();
      await tester.pump();
      expect(fixture.nameInputs, ['Ada']);
      final ended = fixture.bloc.stream.firstWhere(
        (s) => s is AuthUnauthenticated,
      );
      fixture.bloc.add(const AuthSessionRevoked());
      await ended;
      await tester.pumpAndSettle();
      pending.complete(
        Right(
          User(
            id: phaseSixUser.id,
            email: phaseSixUser.email,
            emailVerified: false,
            createdAt: phaseSixUser.createdAt,
            name: 'Ada',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(fixture.bloc.state, isA<AuthUnauthenticated>());
      expect(find.byKey(const Key('login_screen')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
