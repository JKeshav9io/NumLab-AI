import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/solver_layout.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class SolverMethodSelector extends StatelessWidget {
  const SolverMethodSelector({
    required this.methods,
    required this.selected,
    required this.onSelected,
    super.key,
  });
  final List<SolverMethodConfig> methods;
  final String selected;
  final ValueChanged<String> onSelected;

  void _select(String? id) {
    if (id != null && id != selected) onSelected(id);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide =
          constraints.maxWidth >= SolverLayout.methodSelectorWidth &&
          MediaQuery.textScalerOf(context).scale(1) <=
              AppDimensions.largeTextThreshold;
      return Column(
        key: Key(wide ? 'method_selector_wide' : 'method_selector_compact'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              'Select Solver Method',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          const AppGap(extent: AppSpacing.sm),
          if (wide)
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                for (final method in methods)
                  ChoiceChip(
                    key: Key('method_chip_${method.id}'),
                    label: Text(method.name),
                    selected: method.id == selected,
                    chipAnimationStyle: ChipAnimationStyle(
                      selectAnimation: AppMotion.style(context),
                    ),
                    onSelected: (value) {
                      if (value) _select(method.id);
                    },
                  ),
              ],
            )
          else
            InputDecorator(
              decoration: const InputDecoration(labelText: 'Method'),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  key: const Key('method_selector_dropdown'),
                  value: selected,
                  isExpanded: true,
                  itemHeight: null,
                  items: [
                    for (final method in methods)
                      DropdownMenuItem(
                        key: Key('method_dropdown_item_${method.id}'),
                        value: method.id,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.sm,
                          ),
                          child: Text(method.name),
                        ),
                      ),
                  ],
                  onChanged: _select,
                ),
              ),
            ),
        ],
      );
    },
  );
}
