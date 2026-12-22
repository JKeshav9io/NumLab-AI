import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_motion.dart';

class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
    super.key,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => FilterChip(
    label: Text(label),
    avatar: icon == null ? null : Icon(icon),
    selected: selected,
    onSelected: onSelected,
    chipAnimationStyle: ChipAnimationStyle(
      enableAnimation: AppMotion.style(context),
      selectAnimation: AppMotion.style(context),
      avatarDrawerAnimation: AppMotion.style(context),
      deleteDrawerAnimation: AppMotion.style(context),
    ),
  );
}
