import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_radii.dart';
import 'package:numlab_frontend/core/theme/app_spacing.dart';

class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    this.onTap,
    this.color,
    this.padding = AppSpacing.card,
    this.selected = false,
    super.key,
  });

  final Widget child;
  final Color? color;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final content = Padding(padding: padding, child: child);
    return Semantics(
      button: onTap == null ? null : true,
      selected: onTap == null ? null : selected,
      child: Card(
        color: selected ? colors.primaryContainer : color,
        shape: selected
            ? RoundedRectangleBorder(
                borderRadius: AppRadii.card,
                side: BorderSide(color: colors.primary),
              )
            : null,
        child: onTap == null
            ? content
            : InkWell(
                onTap: onTap,
                borderRadius: AppRadii.card,
                child: content,
              ),
      ),
    );
  }
}
