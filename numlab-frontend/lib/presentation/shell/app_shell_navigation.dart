import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/layout/app_layout.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/discovery/home_actions.dart';
import 'package:numlab_frontend/presentation/shell/app_destination.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class AppShellNavigation extends StatelessWidget {
  const AppShellNavigation({
    required this.destination,
    required this.onSelected,
    this.rail = false,
    this.router,
    super.key,
  });

  final AppDestination destination;
  final ValueChanged<AppDestination> onSelected;
  final bool rail;
  final GoRouter? router;

  @override
  Widget build(BuildContext context) {
    final largeText =
        MediaQuery.textScalerOf(context).scale(1) >
        AppDimensions.largeTextThreshold;
    final theme = Theme.of(context);
    if (rail) {
      return SafeArea(
        child: NavigationRail(
          scrollable: true,
          key: const Key('shell_navigation_rail'),
          selectedIndex: destination.index,
          minWidth: AppLayout.railWidth,
          labelType: largeText
              ? NavigationRailLabelType.none
              : NavigationRailLabelType.all,
          backgroundColor: theme.colorScheme.surface,
          indicatorColor: theme.colorScheme.primaryContainer,
          selectedIconTheme: IconThemeData(
            color: theme.colorScheme.primary,
          ),
          unselectedIconTheme: IconThemeData(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          selectedLabelTextStyle: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
          unselectedLabelTextStyle: theme.textTheme.labelSmall,
          onDestinationSelected: (index) =>
              onSelected(AppDestination.values[index]),
          destinations: [
            for (final item in AppDestination.values)
              NavigationRailDestination(
                icon: Tooltip(message: item.label, child: Icon(item.icon)),
                selectedIcon: Tooltip(
                  message: item.label,
                  child: Icon(item.selectedIcon),
                ),
                label: Text(item.label),
              ),
          ],
        ),
      );
    }
    return Theme(
      data: theme.copyWith(
        navigationBarTheme: theme.navigationBarTheme.copyWith(
          labelBehavior: largeText
              ? NavigationDestinationLabelBehavior.alwaysHide
              : NavigationDestinationLabelBehavior.alwaysShow,
        ),
      ),
      child: AppNavigationBar(
        key: const Key('shell_navigation_bar'),
        destinations: [
          for (final item in AppDestination.values) ...[
            if (item == AppDestination.history)
              Center(child: HomeCreateMenu(router: router)),
            NavigationDestination(
              icon: Icon(item.icon),
              selectedIcon: Icon(item.selectedIcon),
              label: item.label,
              tooltip: item.label,
            ),
          ],
        ],
        selectedIndex: destination.index < 2
            ? destination.index
            : destination.index + 1,
        onDestinationSelected: (index) {
          if (index != 2) {
            onSelected(AppDestination.values[index < 2 ? index : index - 1]);
          }
        },
      ),
    );
  }
}
