import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_motion.dart';

/// A controlled visual primitive, not an application shell or route registry.
class AppNavigationBar extends StatelessWidget {
  const AppNavigationBar({
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    super.key,
  });

  final List<Widget> destinations;
  final int selectedIndex;
  final ValueChanged<int>? onDestinationSelected;

  @override
  Widget build(BuildContext context) => NavigationBar(
    destinations: destinations,
    selectedIndex: selectedIndex,
    onDestinationSelected: onDestinationSelected,
    animationDuration: AppMotion.duration(context, AppMotion.selection),
  );
}
