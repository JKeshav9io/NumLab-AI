import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/profile/presentation/widgets/profile_menu_row.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});
  @override
  Widget build(BuildContext context) => ProfilePage(
    title: 'Help & Support',
    child: ListView(
      padding: AppSpacing.page,
      children: [
        for (final row in [
          (title: 'How to use NumLab AI', icon: Icons.menu_book_outlined),
          (title: 'FAQs', icon: Icons.help_outline),
          (title: 'Contact Support', icon: Icons.mail_outline),
          (title: 'Feedback', icon: Icons.chat_bubble_outline),
        ]) ...[
          ProfileMenuRow(title: row.title, icon: row.icon, placeholder: true),
          const AppGap(extent: AppSpacing.sm),
        ],
      ],
    ),
  );
}
