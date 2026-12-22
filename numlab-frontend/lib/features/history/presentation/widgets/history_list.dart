import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_semantic_colors.dart';
import 'package:numlab_frontend/core/theme/app_spacing.dart';
import 'package:numlab_frontend/features/history/domain/entities/history_run.dart';
import 'package:numlab_frontend/features/history/presentation/widgets/history_list_item.dart';
import 'package:numlab_frontend/features/history/presentation/widgets/history_refresh.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Scrollable history list view supporting pull-to-refresh and infinite scroll loading.
class HistoryList extends StatefulWidget {
  const HistoryList({
    required this.runs,
    required this.isLoadingMore,
    required this.hasMore,
    this.loadMoreError,
    this.isRefreshing = false,
    this.onLoadMore,
    this.onRefresh,
    this.onRunTap,
    this.onRetryLoadMore,
    this.scrollController,
    super.key,
  });

  final List<HistoryRun> runs;
  final bool isLoadingMore;
  final bool hasMore;
  final bool isRefreshing;
  final String? loadMoreError;
  final VoidCallback? onLoadMore;
  final Future<void> Function()? onRefresh;
  final void Function(String runId)? onRunTap;
  final VoidCallback? onRetryLoadMore;
  final ScrollController? scrollController;

  @override
  State<HistoryList> createState() => _HistoryListState();
}

class _HistoryListState extends State<HistoryList> {
  late ScrollController _scrollController;
  bool _ownsController = false;

  @override
  void initState() {
    super.initState();
    if (widget.scrollController != null) {
      _scrollController = widget.scrollController!;
    } else {
      _scrollController = ScrollController();
      _ownsController = true;
    }
    _scrollController.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(HistoryList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      _scrollController.removeListener(_onScroll);
      if (_ownsController) _scrollController.dispose();
      _ownsController = widget.scrollController == null;
      _scrollController = widget.scrollController ?? ScrollController();
      _scrollController.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    if (_ownsController) {
      _scrollController.dispose();
    }
    super.dispose();
  }

  void _onScroll() {
    if (widget.isRefreshing ||
        !widget.hasMore ||
        widget.isLoadingMore ||
        widget.loadMoreError != null) {
      return;
    }
    if (!_scrollController.hasClients) return;

    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    if (currentScroll >= 0 && currentScroll >= maxScroll - 200) {
      widget.onLoadMore?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return HistoryRefresh(
      key: const Key('history_refresh_indicator'),
      onRefresh: () async => widget.onRefresh?.call(),
      isRefreshing: widget.isRefreshing,
      child: ListView.builder(
        key: const Key('history_list'),
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        itemCount: widget.runs.length + 1,
        itemBuilder: (context, index) {
          if (index < widget.runs.length) {
            final run = widget.runs[index];
            return HistoryListItem(
              run: run,
              onTap: widget.onRunTap == null
                  ? null
                  : () => widget.onRunTap!(run.id),
            );
          }
          if (widget.isLoadingMore) {
            return const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: AppLoadingIndicator(
                key: Key('history_load_more_indicator'),
                label: 'Loading more...',
              ),
            );
          }
          if (widget.loadMoreError != null) {
            return AppNotice(
              status: AppStatus.error,
              message: widget.loadMoreError!,
              key: const Key('history_load_more_error_text'),
              action: AppButton(
                key: const Key('history_load_more_retry_button'),
                label: 'Retry',
                variant: AppButtonVariant.outlined,
                icon: Icons.refresh,
                onPressed: widget.onRetryLoadMore,
              ),
            );
          }
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: widget.hasMore
                ? AppButton(
                    key: const Key('history_load_more_button'),
                    label: 'Load more',
                    variant: AppButtonVariant.outlined,
                    onPressed: widget.isRefreshing ? null : widget.onLoadMore,
                  )
                : const AppStatePanel(
                    key: Key('history_list_end'),
                    icon: Icons.check_circle_outline,
                    title: "You've reached the end",
                    message: 'All your saved calculations are displayed.',
                  ),
          );
        },
      ),
    );
  }
}
