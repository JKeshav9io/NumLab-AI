import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/auth/presentation/screens/screens.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

import '../../../../support/phase_six_support.dart';

void main() {
  testWidgets(
    'registration preserves existing required-only client validation and backend errors',
    (tester) async {
      final source = PhaseSixAuthSource(const AuthUnauthenticated());
      addTearDown(source.close);
      await tester.pumpWidget(phaseSixHarness(const RegisterScreen(), source));
      await tester.enterText(
        find.byKey(const Key('register_email_field')),
        'not-an-email',
      );
      await tester.enterText(
        find.byKey(const Key('register_password_field')),
        '1',
      );
      await phaseSixTap(tester, 'register_submit_button');
      expect(source.events, [
        const AuthRegisterRequested(email: 'not-an-email', password: '1'),
      ]);
      source.change(
        const AuthError(
          failure: ValidationFailure(
            message: 'Invalid email or password requirements.',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Invalid email or password requirements.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<AppTextField>(
              find.byKey(const Key('register_password_field')),
            )
            .controller!
            .text,
        '1',
      );
    },
  );

  for (final registration in [false, true]) {
    final prefix = registration ? 'register' : 'login';
    Widget screen() =>
        registration ? const RegisterScreen() : const LoginScreen();
    for (final dark in [false, true]) {
      testWidgets(
        '$prefix required validation and supported controls ($dark)',
        (tester) async {
          final source = PhaseSixAuthSource(const AuthUnauthenticated());
          addTearDown(source.close);
          await tester.pumpWidget(
            phaseSixHarness(screen(), source, dark: dark),
          );
          expect(find.byType(TextFormField), findsNWidgets(2));
          expect(find.text('NumLab AI'), findsOneWidget);
          expect(find.textContaining('Google'), findsNothing);
          expect(find.textContaining('Forgot password'), findsNothing);
          expect(find.text('Remember me'), findsNothing);
          expect(find.text('Confirm password'), findsNothing);
          expect(find.text('Student'), findsNothing);
          expect(find.text('Guest'), findsNothing);
          await phaseSixTap(tester, '${prefix}_submit_button');
          expect(find.text('Please enter your email'), findsOneWidget);
          expect(find.text('Please enter your password'), findsOneWidget);
          expect(source.events, isEmpty);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        '$prefix raw values visibility and controllers survive theme keyboard and scale ($dark)',
        (tester) async {
          final source = PhaseSixAuthSource(const AuthUnauthenticated());
          addTearDown(source.close);
          await tester.pumpWidget(
            phaseSixHarness(screen(), source, dark: dark),
          );
          await tester.enterText(
            find.byKey(Key('${prefix}_email_field')),
            '  raw@example.com  ',
          );
          await tester.enterText(
            find.byKey(Key('${prefix}_password_field')),
            ' pAss1 with spaces ',
          );
          final email = tester
              .widget<AppTextField>(find.byKey(Key('${prefix}_email_field')))
              .controller!;
          final password =
              tester
                    .widget<AppTextField>(
                      find.byKey(Key('${prefix}_password_field')),
                    )
                    .controller!
                ..selection = const TextSelection(
                  baseOffset: 2,
                  extentOffset: 6,
                );
          await phaseSixTap(tester, '${prefix}_password_visibility');
          expect(
            tester
                .widget<AppTextField>(
                  find.byKey(Key('${prefix}_password_field')),
                )
                .obscureText,
            isFalse,
          );
          expect(
            password.selection,
            const TextSelection(baseOffset: 2, extentOffset: 6),
          );
          await tester.pumpWidget(
            phaseSixHarness(
              screen(),
              source,
              dark: !dark,
              scale: 3,
              keyboard: 180,
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<AppTextField>(find.byKey(Key('${prefix}_email_field')))
                .controller,
            same(email),
          );
          expect(
            tester
                .widget<AppTextField>(
                  find.byKey(Key('${prefix}_password_field')),
                )
                .controller,
            same(password),
          );
          expect(email.text, '  raw@example.com  ');
          expect(password.text, ' pAss1 with spaces ');
          await phaseSixTap(tester, '${prefix}_submit_button');
          expect(source.events, [
            if (registration)
              const AuthRegisterRequested(
                email: 'raw@example.com',
                password: ' pAss1 with spaces ',
              )
            else
              const AuthLoginRequested(
                email: 'raw@example.com',
                password: ' pAss1 with spaces ',
              ),
          ]);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        '$prefix pending submissions lock fields; failure enables manual retry ($dark)',
        (tester) async {
          final source = PhaseSixAuthSource(const AuthUnauthenticated());
          addTearDown(source.close);
          await tester.pumpWidget(
            phaseSixHarness(screen(), source, dark: dark),
          );
          await tester.enterText(
            find.byKey(Key('${prefix}_email_field')),
            'student@example.com',
          );
          await tester.enterText(
            find.byKey(Key('${prefix}_password_field')),
            'Pass1234',
          );
          final submit = tester
              .widget<AppButton>(find.byKey(Key('${prefix}_submit_button')))
              .onPressed!;
          submit();
          submit();
          submit();
          await tester.pump();
          await tester.pump();
          expect(source.events, hasLength(1));
          expect(
            tester
                .widget<AppTextField>(find.byKey(Key('${prefix}_email_field')))
                .enabled,
            isFalse,
          );
          expect(
            tester
                .widget<AppTextField>(
                  find.byKey(Key('${prefix}_password_field')),
                )
                .enabled,
            isFalse,
          );
          expect(
            tester
                .widget<AppButton>(find.byKey(Key('${prefix}_submit_button')))
                .onPressed,
            isNull,
          );
          expect(
            find.byKey(Key('${prefix}_loading_indicator')),
            findsOneWidget,
          );
          source.change(const AuthLoading());
          await tester.pump();
          source.change(
            const AuthError(
              failure: NetworkFailure(
                message: 'Offline. Retry when connected.',
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Offline. Retry when connected.'), findsOneWidget);
          expect(
            tester
                .widget<AppTextField>(
                  find.byKey(Key('${prefix}_password_field')),
                )
                .controller!
                .text,
            'Pass1234',
          );
          await phaseSixTap(tester, '${prefix}_submit_button');
          expect(source.events, hasLength(2));
        },
      );
    }

    testWidgets(
      '$prefix native Next/Done follows focus order and submits once',
      (tester) async {
        final source = PhaseSixAuthSource(const AuthUnauthenticated());
        addTearDown(source.close);
        await tester.pumpWidget(phaseSixHarness(screen(), source));
        await tester.enterText(
          find.byKey(Key('${prefix}_email_field')),
          'student@example.com',
        );
        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pump();
        expect(
          tester
              .widget<AppTextField>(find.byKey(Key('${prefix}_password_field')))
              .focusNode!
              .hasFocus,
          isTrue,
        );
        await tester.enterText(
          find.byKey(Key('${prefix}_password_field')),
          'Pass1234',
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        await tester.pump();
        expect(source.events, hasLength(1));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '$prefix disposes owned editing resources and keeps borrowed auth alive',
      (tester) async {
        final source = PhaseSixAuthSource(const AuthUnauthenticated());
        addTearDown(source.close);
        await tester.pumpWidget(phaseSixHarness(screen(), source));
        final staleSubmit = tester
            .widget<AppButton>(find.byKey(Key('${prefix}_submit_button')))
            .onPressed!;
        final fields = tester
            .widgetList<AppTextField>(find.byType(AppTextField))
            .toList();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        for (final field in fields) {
          expect(
            () => field.controller!.addListener(() {}),
            throwsFlutterError,
          );
          expect(() => field.focusNode!.addListener(() {}), throwsFlutterError);
        }
        staleSubmit();
        expect(source.events, isEmpty);
        expect(source.isClosed, isFalse);
        expect(source.controller.hasListener, isFalse);
      },
    );

    for (final size in [const Size(320, 568), const Size(1280, 900)]) {
      for (final scale in [1.0, 3.0]) {
        testWidgets('$prefix $size ${scale}x with keyboard and long errors', (
          tester,
        ) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final source = PhaseSixAuthSource(
            AuthError(
              failure: ServerFailure(
                message: List.filled(
                  8,
                  'A returned authentication error.',
                ).join(' '),
              ),
            ),
          );
          addTearDown(source.close);
          await tester.pumpWidget(
            phaseSixHarness(
              screen(),
              source,
              scale: scale,
              keyboard: 180,
              dark: scale == 3,
            ),
          );
          await tester.ensureVisible(
            find.byKey(Key('${prefix}_submit_button')),
          );
          await tester.pumpAndSettle();
          expect(
            tester.getSize(find.byKey(Key('${prefix}_submit_button'))).height,
            greaterThanOrEqualTo(48),
          );
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('$prefix touch targets and labels are accessible', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final source = PhaseSixAuthSource(const AuthUnauthenticated());
      addTearDown(source.close);
      await tester.pumpWidget(phaseSixHarness(screen(), source));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });
  }
}
