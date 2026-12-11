import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/discovery/solver_method_card.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/solver_layout.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Bounded registry metadata with lazy rows and natural, wrapping card heights.
class SolverCategoryMethods extends StatelessWidget {
  const SolverCategoryMethods({
    required this.category,
    required this.methods,
    this.showCount = true,
    super.key,
  });
  final SolverCategory category;
  final List<SolverMethodConfig> methods;
  final bool showCount;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      final columns =
          constraints.crossAxisExtent >= SolverLayout.explorerColumnsWidth &&
              MediaQuery.textScalerOf(context).scale(1) <=
                  AppDimensions.largeTextThreshold
          ? 2
          : 1;
      return SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              key: Key('discovery_category_${category.id}'),
              padding: AppSpacing.page,
              child: AppSection(
                title: category.displayName,
                subtitle: category.description,
                trailing: showCount
                    ? AppBadge(
                        label:
                            '${methods.length} ${methods.length == 1 ? 'method' : 'methods'}',
                      )
                    : null,
                child: const SizedBox.shrink(),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            sliver: SliverList.builder(
              itemCount: (methods.length / columns).ceil(),
              itemBuilder: (context, row) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: SolverMethodCard(method: methods[row * columns]),
                    ),
                    if (columns == 2) ...[
                      const AppGap(axis: Axis.horizontal),
                      Expanded(
                        child: row * columns + 1 < methods.length
                            ? SolverMethodCard(
                                method: methods[row * columns + 1],
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}
