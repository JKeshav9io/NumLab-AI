import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class SolverFormActions extends StatelessWidget {
  const SolverFormActions({required this.submitting, super.key});

  final bool submitting;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final stacked =
          constraints.maxWidth < AppDimensions.compactWidth ||
          MediaQuery.textScalerOf(context).scale(1) >
              AppDimensions.largeTextThreshold;
      final reset = AppButton(
        key: const Key('solver_reset_button'),
        label: 'Reset',
        icon: Icons.refresh,
        variant: AppButtonVariant.outlined,
        fullWidth: stacked,
        onPressed: submitting
            ? null
            : () {
                FocusScope.of(context).unfocus();
                context.read<SolverFormBloc>().add(
                  const SolverFormResetRequested(),
                );
              },
      );
      final solve = AppButton(
        key: const Key('solver_submit_button'),
        label: submitting ? 'Calculating...' : 'Run Solver',
        loadingLabel: 'Calculating...',
        icon: Icons.arrow_forward,
        isLoading: submitting,
        fullWidth: true,
        onPressed: submitting
            ? null
            : () {
                FocusScope.of(context).unfocus();
                context.read<SolverFormBloc>().add(const SolverFormSubmitted());
              },
      );
      return stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                solve,
                const AppGap(extent: AppSpacing.sm),
                reset,
              ],
            )
          : Row(
              children: [
                reset,
                const AppGap(axis: Axis.horizontal, extent: AppSpacing.sm),
                Expanded(child: solve),
              ],
            );
    },
  );
}
