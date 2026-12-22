import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/auth/domain/entities/user.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/history/domain/entities/entities.dart';
import 'package:numlab_frontend/features/profile/presentation/profile_screen.dart';
import 'package:numlab_frontend/features/profile/presentation/screens/account_information_screen.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

import '../../../../support/phase_six_support.dart';

void main() {
  for (final all in [false, true]) {
    testWidgets(
      'confirmed logout cannot target an immediately replaced same-user session, all=$all',
      (tester) async {
        final source = PhaseSixAuthSource(
          AuthAuthenticated(user: phaseSixUser),
        );
        addTearDown(source.close);
        await tester.pumpWidget(
          phaseSixHarness(
            all ? const AccountInformationScreen() : const ProfileScreen(),
            source,
          ),
        );
        await tester.pumpAndSettle();
        if (all) {
          await tester.tap(find.byKey(const Key('account_settings_menu')));
          await tester.pumpAndSettle();
        }
        await phaseSixTap(
          tester,
          all ? 'profile_logout_all_button' : 'profile_logout_button',
        );
        await tester.pumpAndSettle();
        final confirm = tester
            .widget<AppButton>(find.byKey(const Key('profile_logout_confirm')))
            .onPressed!;
        confirm();
        source
          ..change(const AuthLoading())
          ..change(AuthAuthenticated(user: phaseSixUser));
        await tester.pumpAndSettle();
        expect(source.events, isEmpty);
        expect(find.byType(AppDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final dark in [false, true]) {
    testWidgets(
      'Profile supported data and unavailable state boundaries ($dark)',
      (tester) async {
        final source = PhaseSixAuthSource(
          AuthAuthenticated(user: phaseSixUser),
        );
        addTearDown(source.close);
        final summary = PhaseSixHistoryUseCase();
        await tester.pumpWidget(
          phaseSixHarness(
            ProfileScreen(getHistoryRunsUseCase: summary),
            source,
            dark: dark,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('student@example.com'), findsOneWidget);
        expect(find.text('ID: student'), findsNothing);
        expect(find.text(phaseSixUser.displayName), findsOneWidget);
        expect(find.text('Updated: Not supplied'), findsNothing);
        expect(find.text('Last Login: Never'), findsNothing);

        expect(find.text('42'), findsOneWidget);
        expect(summary.limits, [1]);
        for (final unsupported in [
          'Edit Profile',
          'Delete Account',
          'IP Address',
        ]) {
          expect(find.text(unsupported), findsNothing);
        }
        source.change(const AuthLoading(message: 'Refreshing account...'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('profile_loading_indicator')),
          findsOneWidget,
        );
        expect(find.text('Refreshing account...'), findsOneWidget);
        expect(find.text('student@example.com'), findsNothing);
        source.change(
          const AuthError(
            failure: NetworkFailure(message: 'Profile is offline.'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Profile is offline.'), findsOneWidget);
        await phaseSixTap(tester, 'profile_retry_button');
        expect(source.events, [const AuthGetCurrentUserRequested()]);
        source.change(const AuthUnauthenticated());
        await tester.pumpAndSettle();
        expect(find.text('Sign in to view your profile.'), findsOneWidget);
        expect(find.text('student@example.com'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    for (final all in [false, true]) {
      testWidgets('Profile logout confirmation/cancellation all=$all ($dark)', (
        tester,
      ) async {
        final source = PhaseSixAuthSource(
          AuthAuthenticated(user: phaseSixUser),
        );
        addTearDown(source.close);
        await tester.pumpWidget(
          phaseSixHarness(
            all
                ? const AccountInformationScreen()
                : ProfileScreen(
                    getHistoryRunsUseCase: PhaseSixHistoryUseCase(),
                  ),
            source,
            dark: dark,
          ),
        );
        await tester.pumpAndSettle();
        final key = all ? 'profile_logout_all_button' : 'profile_logout_button';
        if (all) {
          await tester.tap(find.byKey(const Key('account_settings_menu')));
          await tester.pumpAndSettle();
        }
        await phaseSixTap(tester, key);
        await tester.pumpAndSettle();
        expect(source.events, isEmpty);
        expect(find.byType(AppDialog), findsOneWidget);
        await phaseSixTap(tester, 'profile_logout_cancel');
        await tester.pumpAndSettle();
        expect(source.events, isEmpty);
        if (all) {
          await tester.tap(find.byKey(const Key('account_settings_menu')));
          await tester.pumpAndSettle();
        }
        await phaseSixTap(tester, key);
        await tester.pumpAndSettle();
        final confirm = tester
            .widget<AppButton>(find.byKey(const Key('profile_logout_confirm')))
            .onPressed!;
        confirm();
        confirm();
        await tester.pumpAndSettle();
        expect(source.events, [
          if (all)
            const AuthLogoutAllRequested()
          else
            const AuthLogoutRequested(),
        ]);
        expect(
          find.byKey(const Key('profile_loading_indicator')),
          findsOneWidget,
        );
        expect(find.byType(AppDialog), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final replacement in [
    const AuthUnauthenticated(),
    AuthAuthenticated(
      user: User(
        id: 'other',
        email: 'other@example.com',
        emailVerified: true,
        createdAt: DateTime(2026),
      ),
    ),
  ]) {
    testWidgets(
      'logout confirmation closes safely when account changes to ${replacement.runtimeType}',
      (tester) async {
        final source = PhaseSixAuthSource(
          AuthAuthenticated(user: phaseSixUser),
        );
        addTearDown(source.close);
        await tester.pumpWidget(
          phaseSixHarness(
            ProfileScreen(getHistoryRunsUseCase: PhaseSixHistoryUseCase()),
            source,
          ),
        );
        await tester.pumpAndSettle();
        await phaseSixTap(tester, 'profile_logout_button');
        await tester.pumpAndSettle();
        final confirm = tester
            .widget<AppButton>(find.byKey(const Key('profile_logout_confirm')))
            .onPressed!;
        source.change(replacement);
        await tester.pumpAndSettle();
        expect(find.byType(AppDialog), findsNothing);
        confirm();
        await tester.pumpAndSettle();
        expect(source.events, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'leaving Profile disposes an open owned confirmation without popping another route',
    (tester) async {
      final source = PhaseSixAuthSource(AuthAuthenticated(user: phaseSixUser));
      addTearDown(source.close);
      await tester.pumpWidget(phaseSixHarness(const ProfileScreen(), source));
      await tester.pumpAndSettle();
      await phaseSixTap(tester, 'profile_logout_button');
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        phaseSixHarness(const Scaffold(body: Text('Replacement page')), source),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AppDialog), findsNothing);
      expect(find.text('Replacement page'), findsOneWidget);
      expect(source.events, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'summary does not refetch on harmless rebuild and rejects old account response',
    (tester) async {
      final first = Completer<Either<Failure, PaginatedHistory>>();
      final second = Completer<Either<Failure, PaginatedHistory>>();
      final summary = PhaseSixHistoryUseCase();
      var calls = 0;
      summary.handler = () => ++calls == 1 ? first.future : second.future;
      final source = PhaseSixAuthSource(AuthAuthenticated(user: phaseSixUser));
      addTearDown(source.close);
      await tester.pumpWidget(
        phaseSixHarness(ProfileScreen(getHistoryRunsUseCase: summary), source),
      );
      await tester.pump();
      await tester.pumpWidget(
        phaseSixHarness(
          ProfileScreen(getHistoryRunsUseCase: summary),
          source,
          dark: true,
          scale: 2,
        ),
      );
      await tester.pump();
      expect(summary.limits, [1]);
      source.change(
        AuthAuthenticated(
          user: User(
            id: 'other',
            email: 'other@example.com',
            emailVerified: true,
            createdAt: DateTime(2026),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(summary.limits, [1, 1]);
      first.complete(
        const Right(
          PaginatedHistory(
            runs: [],
            pagination: Pagination(
              total: 777,
              limit: 1,
              offset: 0,
              hasMore: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('777'), findsNothing);
      second.complete(
        const Right(
          PaginatedHistory(
            runs: [],
            pagination: Pagination(
              total: 7,
              limit: 1,
              offset: 0,
              hasMore: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('7'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final size in [
    const Size(320, 568),
    const Size(390, 844),
    const Size(800, 1024),
    const Size(1280, 900),
  ]) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 3.0]) {
        testWidgets(
          'Profile long account fields at $size and ${scale}x, dark=$dark',
          (
            tester,
          ) async {
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            tester.view.viewInsets = const FakeViewPadding(bottom: 160);
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
            addTearDown(tester.view.resetViewInsets);
            await tester.binding.setSurfaceSize(size);
            addTearDown(() => tester.binding.setSurfaceSize(null));
            final user = User(
              id: List.filled(15, 'user-').join(),
              email: '${List.filled(8, 'long.name').join('.')}@example.com',
              emailVerified: true,
              createdAt: DateTime(2026),
            );
            final source = PhaseSixAuthSource(AuthAuthenticated(user: user));
            addTearDown(source.close);
            await tester.pumpWidget(
              phaseSixHarness(
                const AccountInformationScreen(),
                source,
                scale: scale,
                keyboard: 160,
                dark: dark,
              ),
            );
            await tester.pumpAndSettle();
            await tester.scrollUntilVisible(
              find.byKey(const Key('account_email')),
              200,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            expect(find.text(user.email), findsOneWidget);
            final identity = find.descendant(
              of: find.byKey(const Key('account_email')),
              matching: find.byType(AppCard),
            );
            expect(
              tester.getSize(identity).width,
              lessThanOrEqualTo(AppDimensions.sheetWidth),
            );
            await tester.scrollUntilVisible(
              find.byKey(const Key('account_member_since')),
              200,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            expect(find.text('Member Since'), findsOneWidget);
            await tester.tap(find.byKey(const Key('account_settings_menu')));
            await tester.pumpAndSettle();
            await phaseSixTap(tester, 'profile_logout_all_button');
            await tester.pumpAndSettle();
            await tester.ensureVisible(
              find.byKey(const Key('profile_logout_cancel')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            await phaseSixTap(tester, 'profile_logout_cancel');
            await tester.pumpAndSettle();
            expect(source.events, isEmpty);
          },
        );
      }
    }
  }
}
