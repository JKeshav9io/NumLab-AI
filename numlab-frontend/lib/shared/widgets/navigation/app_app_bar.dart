import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_dimensions.dart';

/// No router dependency: leading controls and navigation remain caller-owned.
class AppAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AppAppBar({
    required this.title,
    this.leading,
    this.centerTitle,
    this.actions = const [],
    this.automaticallyImplyLeading = true,
    super.key,
  });

  final String title;
  final bool? centerTitle;
  final Widget? leading;
  final List<Widget> actions;
  final bool automaticallyImplyLeading;

  @override
  Size get preferredSize => const Size.fromHeight(AppDimensions.toolbar);

  @override
  Widget build(BuildContext context) => AppBar(
    title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
    leading: leading,
    centerTitle: centerTitle,
    actions: actions,
    automaticallyImplyLeading: automaticallyImplyLeading,
  );
}
