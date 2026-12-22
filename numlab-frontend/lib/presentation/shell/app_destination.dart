import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/router/app_router.dart';

enum AppDestination {
  home('Home', Icons.home_outlined, Icons.home),
  explore('Explore', Icons.search, Icons.manage_search),
  history('History', Icons.history_outlined, Icons.history),
  profile('Profile', Icons.person_outline, Icons.person);

  const AppDestination(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;

  String get location => switch (this) {
    home => AppRoutes.home,
    explore => AppRoutes.explorer,
    history => AppRoutes.history,
    profile => AppRoutes.profile,
  };

  static AppDestination? fromUri(Uri uri) {
    final path = uri.path;
    if (path == '/') {
      return uri.queryParameters['view'] == 'explore' ? explore : home;
    }
    if (path == AppRoutes.explorer ||
        path.startsWith('${AppRoutes.workspacePrefix}/') ||
        path.startsWith('${AppRoutes.solverPrefix}/')) {
      return explore;
    }
    if (path == AppRoutes.history || path.startsWith('${AppRoutes.history}/')) {
      return history;
    }
    if (path == AppRoutes.profile || path.startsWith('${AppRoutes.profile}/')) {
      return profile;
    }
    return null;
  }
}
