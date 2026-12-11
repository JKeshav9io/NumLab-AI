import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/auth/domain/entities/user.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// The existing profile identity, backed by the authenticated user.
class ProfileAccountCard extends StatelessWidget {
  const ProfileAccountCard({required this.user, super.key});
  final User user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppWaveBackground(
      height: AppWaveTokens.identityHeight,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: ProfileAvatar(user: user)),
            const AppGap(),
            SelectableText(
              user.displayName,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            const AppGap(extent: AppSpacing.xs),
            SelectableText(
              user.email,
              key: const Key('profile_user_email'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared identity avatar; image uploads are an explicit placeholder.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({required this.user, super.key});
  final User user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      alignment: Alignment.bottomRight,
      children: [
        ExcludeSemantics(
          child: CircleAvatar(
            radius: AppSpacing.xxl,
            backgroundColor: theme.colorScheme.primaryContainer,
            foregroundColor: theme.colorScheme.onPrimaryContainer,
            child: Text(
              user.displayName.isEmpty
                  ? '?'
                  : user.displayName.characters.first.toUpperCase(),
              style: theme.textTheme.headlineMedium,
            ),
          ),
        ),
        Material(
          color: theme.colorScheme.surfaceContainerHighest,
          shape: const CircleBorder(),
          child: AppIconButton(
            tooltip: 'Change profile photo — Coming soon',
            icon: Icons.camera_alt_outlined,
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Coming soon')),
            ),
          ),
        ),
      ],
    );
  }
}
