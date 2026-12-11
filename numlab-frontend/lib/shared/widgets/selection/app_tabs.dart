import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_component_themes.dart';
import 'package:numlab_frontend/core/theme/app_dimensions.dart';
import 'package:numlab_frontend/core/theme/app_motion.dart';
import 'package:numlab_frontend/core/theme/app_spacing.dart';

/// Caller owns/disposes the controller. Only the header listens to its changes.
/// Explicit animateTo duration also honors reduced motion for external controllers.
class AppTabs extends StatelessWidget {
  const AppTabs({
    required this.labels,
    required this.controller,
    this.onTap,
    super.key,
  });

  final List<String> labels;
  final TabController controller;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      assert(
        labels.length == controller.length,
        'Labels must match controller length.',
      );
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      final width = (constraints.maxWidth - AppSpacing.control.horizontal)
          .clamp(AppDimensions.touchTarget, double.infinity);
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var index = 0; index < labels.length; index++)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
                  child: Semantics(
                    selected: controller.index == index,
                    inMutuallyExclusiveGroup: true,
                    child: TextButton(
                      style: AppComponentThemes.text(colors, theme.textTheme)
                          .copyWith(
                            animationDuration: AppMotion.duration(
                              context,
                              AppMotion.selection,
                            ),
                            foregroundColor: WidgetStatePropertyAll(
                              controller.index == index
                                  ? colors.onPrimary
                                  : colors.onSurfaceVariant,
                            ),
                            backgroundColor: WidgetStatePropertyAll(
                              controller.index == index
                                  ? colors.primary
                                  : colors.surfaceContainer,
                            ),
                          ),
                      onPressed: () {
                        controller.animateTo(
                          index,
                          duration: AppMotion.duration(
                            context,
                            AppMotion.selection,
                          ),
                        );
                        onTap?.call(index);
                      },
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: width),
                        child: Text(labels[index], textAlign: TextAlign.center),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
