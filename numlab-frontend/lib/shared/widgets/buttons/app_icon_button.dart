import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_component_themes.dart';
import 'package:numlab_frontend/core/theme/app_motion.dart';
import 'package:numlab_frontend/shared/widgets/feedback/app_loading_indicator.dart';

class AppIconButton extends StatelessWidget {
  const AppIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.selectedIcon,
    this.isSelected,
    this.isLoading = false,
    this.loadingLabel = 'Loading',
    this.focusNode,
    super.key,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool? isSelected;
  final bool isLoading;
  final String loadingLabel;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: isLoading,
    value: isLoading ? loadingLabel : null,
    child: IconButton(
      tooltip: tooltip,
      onPressed: isLoading ? null : onPressed,
      focusNode: focusNode,
      isSelected: isSelected,
      style: AppComponentThemes.icon(Theme.of(context).colorScheme).copyWith(
        animationDuration: AppMotion.duration(context, AppMotion.feedback),
      ),
      icon: isLoading
          ? const ExcludeSemantics(child: AppLoadingIndicator())
          : Icon(icon),
      selectedIcon: isLoading
          ? null
          : selectedIcon == null
          ? null
          : Icon(selectedIcon),
    ),
  );
}
