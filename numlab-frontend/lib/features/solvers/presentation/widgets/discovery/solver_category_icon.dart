import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';

class SolverCategoryIcon extends StatelessWidget {
  const SolverCategoryIcon({
    required this.category,
    this.distinctTint = false,
    super.key,
  });
  final SolverCategory category;
  final bool distinctTint;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final semantic = AppSemanticColors.of(context);
    final tone = switch (category) {
      SolverCategory.integration => semantic.info,
      SolverCategory.ode => AppStatusColors(
        colors.primary,
        colors.primaryContainer,
      ),
      SolverCategory.linearAlgebra => AppStatusColors(
        colors.secondary,
        colors.secondaryContainer,
      ),
      SolverCategory.interpolation => AppStatusColors(
        colors.tertiary,
        colors.tertiaryContainer,
      ),
      SolverCategory.differentiation => semantic.success,
      SolverCategory.rootFinding => semantic.warning,
    };
    final foreground = distinctTint ? tone.foreground : colors.primary;
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.compact),
        decoration: BoxDecoration(
          color: distinctTint ? tone.background : colors.primaryContainer,
          borderRadius: AppRadii.control,
        ),
        child: category == SolverCategory.integration
            ? Text(
                '∫',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(color: foreground),
              )
            : Icon(
                switch (category) {
                  SolverCategory.rootFinding => Icons.adjust,
                  SolverCategory.linearAlgebra => Icons.grid_on,
                  SolverCategory.interpolation => Icons.polyline_outlined,
                  SolverCategory.ode => Icons.show_chart,
                  SolverCategory.differentiation => Icons.timeline,
                  SolverCategory.integration => Icons.functions,
                },
                color: foreground,
                size: AppDimensions.icon,
              ),
      ),
    );
  }
}
