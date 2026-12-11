import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/app.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/history/domain/usecases/get_history_runs_use_case.dart';
import 'package:numlab_frontend/features/profile/domain/entities/profile_preferences.dart';
import 'package:numlab_frontend/features/profile/presentation/bloc/preferences_bloc.dart';
import 'package:numlab_frontend/injection_container.dart';

import '../../../core/storage/secure_storage_service_test.dart';
import '../../../support/phase_six_support.dart';

void main() {
  testWidgets(
    'root theme persists over new app instances and System follows platform brightness',
    (tester) async {
      final storage = FakeFlutterSecureStorage();
      Future<void> boot() async {
        await tester.runAsync(sl.reset);
        await initDependencies();
        await sl.unregister<FlutterSecureStorage>();
        sl.registerSingleton<FlutterSecureStorage>(storage);
        await sl.unregister<AuthBloc>();
        sl.registerSingleton<AuthBloc>(
          PhaseSixAuthSource(AuthAuthenticated(user: phaseSixUser)),
          dispose: (bloc) => bloc.close(),
        );
        await sl.unregister<GetHistoryRunsUseCase>();
        sl.registerSingleton<GetHistoryRunsUseCase>(PhaseSixHistoryUseCase());
        await sl.unregister<AppRouter>();
        sl.registerSingleton<AppRouter>(
          AppRouter(
            authBloc: sl<AuthBloc>(),
            initialLocation: AppRoutes.profile,
          ),
          dispose: (router) => router.dispose(),
        );
        final bloc = sl<PreferencesBloc>();
        final restored = bloc.stream.firstWhere((state) => !state.loading);
        bloc.add(const PreferencesRestored());
        await restored;
        await tester.pumpWidget(const NumLabApp());
        await tester.pumpAndSettle();
      }

      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(sl.reset);
        tester.platformDispatcher.clearPlatformBrightnessTestValue();
      });
      await boot();
      await tester.tap(find.byKey(const Key('profile_settings_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('theme_dark')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.dark,
      );
      expect(find.text('Preferences'), findsWidgets);
      sl<PreferencesBloc>().add(const PreferenceMethodSelected('bisection'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await boot();
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.dark,
      );
      expect(
        sl<PreferencesBloc>().state.preferences.defaultMethodId,
        'bisection',
      );
      sl<PreferencesBloc>().add(
        const PreferenceThemeSelected(ThemePreference.system),
      );
      await tester.pumpAndSettle();
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(
        Theme.of(
          tester.element(find.byKey(const Key('profile_screen'))),
        ).brightness,
        Brightness.light,
      );
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(
        Theme.of(
          tester.element(find.byKey(const Key('profile_screen'))),
        ).brightness,
        Brightness.dark,
      );
      sl<AppRouter>().router.go(AppRoutes.editName);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField),
        'A draft across theme changes',
      );
      await tester.pump();
      final summary = sl<GetHistoryRunsUseCase>() as PhaseSixHistoryUseCase;
      final reads = summary.limits.length;
      sl<PreferencesBloc>().add(
        const PreferenceThemeSelected(ThemePreference.light),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        'A draft across theme changes',
      );
      expect(
        sl<AppRouter>().router.routerDelegate.currentConfiguration.uri.path,
        AppRoutes.editName,
      );
      expect(summary.limits.length, reads);
      expect(sl<AuthBloc>().state, isA<AuthAuthenticated>());
    },
  );
}
