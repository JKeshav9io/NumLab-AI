import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/home_search_bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/discovery/solver_method_card.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class HomeSearchView extends StatefulWidget {
  const HomeSearchView({super.key});
  @override
  State<HomeSearchView> createState() => _HomeSearchViewState();
}

class _HomeSearchViewState extends State<HomeSearchView> {
  late final TextEditingController _query;
  final _focus = FocusNode();
  @override
  void initState() {
    super.initState();
    _query = TextEditingController(
      text: context.read<HomeSearchBloc>().state.query,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<HomeSearchBloc, HomeSearchState>(
        builder: (context, state) {
          final bloc = context.read<HomeSearchBloc>();
          return Column(
            key: const Key('home_search_active'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: AppTextField(
                      key: const Key('home_search_field'),
                      label: 'Search methods',
                      hint: 'Methods, equations or topics',
                      controller: _query,
                      focusNode: _focus,
                      prefixIcon: Icons.search,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _focus.unfocus(),
                      onChanged: (value) =>
                          bloc.add(HomeSearchQueryChanged(value)),
                      suffix: AppIconButton(
                        icon: Icons.close,
                        tooltip: 'Clear search',
                        onPressed: () {
                          _query.clear();
                          bloc.add(const HomeSearchCleared());
                          _focus.requestFocus();
                        },
                      ),
                    ),
                  ),
                  const AppGap(axis: Axis.horizontal, extent: AppSpacing.xs),
                  AppButton(
                    key: const Key('home_search_cancel'),
                    label: 'Cancel',
                    variant: AppButtonVariant.text,
                    onPressed: () {
                      _focus.unfocus();
                      bloc.add(const HomeSearchCancelled());
                    },
                  ),
                ],
              ),
              const AppGap(),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final filter in HomeSearchFilter.values)
                    AppFilterChip(
                      key: Key('home_filter_${filter.name}'),
                      label: switch (filter) {
                        HomeSearchFilter.all => 'All',
                        HomeSearchFilter.algebra => 'Algebra',
                        HomeSearchFilter.calculus => 'Calculus',
                        HomeSearchFilter.numerical => 'Numerical',
                        HomeSearchFilter.ode => 'ODE',
                      },
                      selected: state.filter == filter,
                      onSelected: (_) =>
                          bloc.add(HomeSearchFilterSelected(filter)),
                    ),
                ],
              ),
              const AppGap(),
              if (state.methods.isEmpty)
                const AppStatePanel(
                  title: 'No matching solvers',
                  message:
                      'Try another method name or change the category filter.',
                  icon: Icons.search_off,
                )
              else
                for (final method in state.methods)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: SolverMethodCard(method: method),
                  ),
            ],
          );
        },
      );
}
