import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/history/domain/usecases/get_history_runs_use_case.dart';
import 'package:numlab_frontend/features/profile/presentation/bloc/profile_history_bloc.dart';
import 'package:numlab_frontend/injection_container.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class ProfileHistoryCard extends StatelessWidget {
  const ProfileHistoryCard({
    this.getHistoryRunsUseCase,
    this.onViewHistory,
    this.bloc,
    super.key = const Key('profile_history_card'),
  });
  final GetHistoryRunsUseCase? getHistoryRunsUseCase;
  final VoidCallback? onViewHistory;
  final ProfileHistoryBloc? bloc;

  @override
  Widget build(BuildContext context) {
    if (bloc != null) {
      return BlocProvider.value(
        value: bloc!,
        child: _HistorySummary(onViewHistory: onViewHistory),
      );
    }
    final useCase =
        getHistoryRunsUseCase ??
        (sl.isRegistered<GetHistoryRunsUseCase>()
            ? sl<GetHistoryRunsUseCase>()
            : null);
    return BlocProvider(
      key: ObjectKey(useCase),
      create: (_) => ProfileHistoryBloc(
        getHistoryRunsUseCase: useCase,
        historyChanges: sl.isRegistered<StreamController<void>>()
            ? sl<StreamController<void>>().stream
            : null,
      )..add(const ProfileHistoryRequested()),
      child: _HistorySummary(onViewHistory: onViewHistory),
    );
  }
}

class _HistorySummary extends StatelessWidget {
  const _HistorySummary({this.onViewHistory});
  final VoidCallback? onViewHistory;

  Widget _historyLink(BuildContext context) => AppButton(
    key: const Key('profile_history_view_all_button'),
    label: 'Open History',
    icon: Icons.arrow_forward,
    variant: AppButtonVariant.text,
    onPressed: () => _open(context),
  );

  void _open(BuildContext context) {
    if (onViewHistory != null) {
      onViewHistory!();
      return;
    }
    if (GoRouter.maybeOf(context) != null) context.go(AppRoutes.history);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<ProfileHistoryBloc, ProfileHistoryState>(
    builder: (context, state) => AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _HistoryHeading(state: state),
          const AppGap(extent: AppSpacing.xs),
          if (state.loading)
            const Center(
              child: AppLoadingIndicator(
                key: Key('profile_history_loading_indicator'),
                label: 'Loading history summary...',
              ),
            )
          else if (state.error != null)
            AppNotice(
              key: const Key('profile_history_error_text'),
              status: AppStatus.error,
              message: state.error!,
              action: AppButton(
                key: const Key('profile_history_retry_button'),
                label: 'Retry',
                variant: AppButtonVariant.outlined,
                onPressed: () => context.read<ProfileHistoryBloc>().add(
                  const ProfileHistoryRequested(),
                ),
              ),
            )
          else if (state.total != null && state.total! >= 0) ...[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                Text(
                  '${state.total}',
                  key: const Key('profile_history_total_count'),
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                _historyLink(context),
              ],
            ),
            if (state.total == 0)
              Text(
                'No calculations performed yet',
                key: const Key('profile_history_subtitle'),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
          ] else
            const Text(
              'History summary unavailable. Open History to view your saved calculations.',
            ),
          if (state.loading ||
              state.error != null ||
              state.total == null ||
              state.total! < 0)
            _historyLink(context),
        ],
      ),
    ),
  );
}

class _HistoryHeading extends StatelessWidget {
  const _HistoryHeading({required this.state});
  final ProfileHistoryState state;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final largeText =
          MediaQuery.textScalerOf(context).scale(1) >
          AppDimensions.largeTextThreshold;
      final width = largeText
          ? constraints.maxWidth
          : (constraints.maxWidth - AppDimensions.touchTarget - AppSpacing.sm)
                .clamp(0.0, double.infinity);
      return Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: width,
            child: Semantics(
              header: true,
              child: Text(
                'Total Calculations',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
          AppIconButton(
            key: const Key('profile_history_refresh_button'),
            icon: Icons.refresh,
            tooltip: 'Refresh History Count',
            onPressed: state.loading || !state.available
                ? null
                : () => context.read<ProfileHistoryBloc>().add(
                    const ProfileHistoryRequested(),
                  ),
          ),
        ],
      );
    },
  );
}
