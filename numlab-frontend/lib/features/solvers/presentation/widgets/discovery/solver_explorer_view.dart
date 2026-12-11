import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/solver_discovery_bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/discovery/solver_category_methods.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class SolverExplorerView extends StatefulWidget {
  const SolverExplorerView({super.key});

  @override
  State<SolverExplorerView> createState() => _SolverExplorerViewState();
}

class _SolverExplorerViewState extends State<SolverExplorerView> {
  late final TextEditingController _query;

  @override
  void initState() {
    super.initState();
    _query = TextEditingController(
      text: context.read<SolverDiscoveryBloc>().state.query,
    );
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<SolverDiscoveryBloc, SolverDiscoveryState>(
    builder: (context, state) {
      final theme = Theme.of(context);
      final bloc = context.read<SolverDiscoveryBloc>();
      final multipleCategories =
          state.methods.map((method) => method.category).toSet().length > 1;
      return CustomScrollView(
        key: const Key('solver_explorer'),
        slivers: [
          SliverPadding(
            padding: AppSpacing.page,
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${SolverMethodRegistry.all.length} numerical methods across ${SolverCategory.values.length} categories',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const AppGap(),
                  AppTextField(
                    key: const Key('solver_discovery_search'),
                    label: 'Search methods or categories',
                    controller: _query,
                    prefixIcon: Icons.search,
                    textInputAction: TextInputAction.search,
                    onChanged: (value) =>
                        bloc.add(SolverDiscoveryQueryChanged(value)),
                    suffix: state.query.isEmpty
                        ? null
                        : AppIconButton(
                            icon: Icons.close,
                            tooltip: 'Clear search',
                            onPressed: () {
                              _query.clear();
                              bloc.add(const SolverDiscoveryQueryChanged(''));
                            },
                          ),
                  ),
                  const AppGap(),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        AppFilterChip(
                          label: 'All',
                          selected: state.category == null,
                          onSelected: (_) => bloc.add(
                            const SolverDiscoveryCategoryChanged(null),
                          ),
                        ),
                        for (final category in SolverCategory.values) ...[
                          const AppGap(
                            axis: Axis.horizontal,
                            extent: AppSpacing.sm,
                          ),
                          AppFilterChip(
                            label: category.displayName,
                            selected: state.category == category,
                            onSelected: (_) => bloc.add(
                              SolverDiscoveryCategoryChanged(category),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const AppGap(),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      '${state.methods.length} ${state.methods.length == 1 ? 'method' : 'methods'}',
                      key: const Key('discovery_result_count'),
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (state.methods.isEmpty)
            SliverToBoxAdapter(
              child: AppStatePanel(
                title: 'No matching solvers',
                message: 'Try another method name or clear your filters.',
                action: AppButton(
                  label: 'Clear search and filters',
                  onPressed: () {
                    _query.clear();
                    bloc.add(const SolverDiscoveryCleared());
                  },
                ),
              ),
            )
          else
            for (final category in SolverCategory.values)
              if (state.methods.any((method) => method.category == category))
                SolverCategoryMethods(
                  category: category,
                  showCount: multipleCategories,
                  methods: state.methods
                      .where((method) => method.category == category)
                      .toList(growable: false),
                ),
        ],
      );
    },
  );
}
