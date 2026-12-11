import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/profile/presentation/screens/about_numlab_screen.dart';
import 'package:numlab_frontend/features/profile/presentation/screens/help_support_screen.dart';
import 'package:numlab_frontend/features/profile/presentation/widgets/profile_account_card.dart';

import '../../../../support/phase_six_support.dart';

void main() {
  for (final dark in [false, true]) {
    for (final help in [false, true]) {
      testWidgets(
        'all ${help ? 'help' : 'legal'} rows remain Coming soon actions ($dark)',
        (tester) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              home: help
                  ? const HelpSupportScreen()
                  : const AboutNumlabScreen(),
            ),
          );
          final labels = help
              ? ['How to use NumLab AI', 'FAQs', 'Contact Support', 'Feedback']
              : ['Terms of Service', 'Privacy Policy', 'Open Source Licenses'];
          for (final label in labels) {
            await tester.ensureVisible(find.text(label));
            await tester.tap(find.text(label));
            await tester.pump();
            expect(find.byType(SnackBar), findsOneWidget);
            expect(find.text(label), findsOneWidget);
            ScaffoldMessenger.of(
              tester.element(find.text(label)),
            ).removeCurrentSnackBar();
            await tester.pumpAndSettle();
          }
          expect(find.text('Coming soon'), findsNWidgets(labels.length));
        },
      );
    }
    testWidgets('camera is an explicit Coming soon placeholder ($dark)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
          home: Scaffold(body: ProfileAvatar(user: phaseSixUser)),
        ),
      );
      await tester.tap(find.byTooltip('Change profile photo — Coming soon'));
      await tester.pump();
      expect(find.text('Coming soon'), findsOneWidget);
    });
  }
}
