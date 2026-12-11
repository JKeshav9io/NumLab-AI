import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/profile/presentation/widgets/profile_menu_row.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class AboutNumlabScreen extends StatelessWidget {
  const AboutNumlabScreen({super.key});
  @override
  Widget build(BuildContext context) => ProfilePage(
    title: 'About NumLab AI',
    child: ListView(
      padding: AppSpacing.page,
      children: [
        const AppGap(extent: AppSpacing.lg),
        const AppBrand(),
        const AppGap(),
        Text(
          'Version 1.0.0+1',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const AppGap(),
        Text(
          'NumLab AI helps you solve mathematical problems with step-by-step solutions, visualizations, and AI-powered explanations.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const AppGap(extent: AppSpacing.lg),
        for (final row in [
          (title: 'Terms of Service', icon: Icons.description_outlined),
          (title: 'Privacy Policy', icon: Icons.lock_outline),
          (title: 'Open Source Licenses', icon: Icons.code_outlined),
        ]) ...[
          ProfileMenuRow(title: row.title, icon: row.icon, placeholder: true),
          const AppGap(extent: AppSpacing.sm),
        ],
      ],
    ),
  );
}
