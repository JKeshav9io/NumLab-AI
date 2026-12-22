import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class ProfileMenuRow extends StatelessWidget {
  const ProfileMenuRow({
    required this.title,
    required this.icon,
    this.onTap,
    this.subtitle,
    this.placeholder = false,
    this.selected = false,
    this.trailing,
    super.key,
  });
  final String title;
  final IconData icon;
  final VoidCallback? onTap;
  final String? subtitle;
  final bool placeholder;
  final bool selected;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => AppCard(
    selected: selected,
    onTap: placeholder
        ? () => ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Coming soon')),
          )
        : onTap,
    child: Row(
      children: [
        Icon(icon, size: AppDimensions.icon),
        const AppGap(axis: Axis.horizontal),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.bodyLarge),
              if (subtitle != null || placeholder) ...[
                const AppGap(extent: AppSpacing.xs),
                Text(
                  placeholder ? 'Coming soon' : subtitle!,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
        const AppGap(axis: Axis.horizontal, extent: AppSpacing.sm),
        trailing ?? const Icon(Icons.chevron_right, size: AppDimensions.icon),
      ],
    ),
  );
}

/// Common composition of the missing profile child pages using current controls.
class ProfilePage extends StatelessWidget {
  const ProfilePage({
    required this.title,
    required this.child,
    this.backTo = AppRoutes.profile,
    this.actions = const [],
    super.key,
  });
  final String title;
  final Widget child;
  final String backTo;
  final List<Widget> actions;

  static void back(BuildContext context, String fallback) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(fallback);
      }
    } else {
      unawaited(Navigator.of(context).maybePop());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppAppBar(
      title: title,
      leading: AppIconButton(
        tooltip: 'Back',
        icon: Icons.arrow_back,
        onPressed: () => back(context, backTo),
      ),
      actions: actions,
    ),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppDimensions.sheetWidth),
          child: child,
        ),
      ),
    ),
  );
}
