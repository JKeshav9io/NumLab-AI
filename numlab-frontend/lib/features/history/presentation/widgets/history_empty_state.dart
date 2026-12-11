import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class HistoryEmptyState extends StatelessWidget {
  const HistoryEmptyState({super.key = const Key('history_empty_state')});

  @override
  Widget build(BuildContext context) => Center(
    child: AppStatePanel(
      key: const Key('history_empty_subtitle'),
      title: 'No calculations yet',
      message:
          'Your saved calculations will appear here after you start solving problems.',
      icon: Icons.history,
      action: AppButton(
        key: const Key('history_explore_button'),
        label: 'Start Exploring',
        icon: Icons.explore_outlined,
        onPressed: () => context.go(AppRoutes.explorer),
      ),
    ),
  );
}
