import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Native gesture mechanics with visible, accessible refresh feedback.
class HistoryRefresh extends StatefulWidget {
  const HistoryRefresh({
    required this.child,
    required this.onRefresh,
    this.isRefreshing = false,
    super.key,
  });
  final Widget child;
  final Future<void> Function() onRefresh;
  final bool isRefreshing;

  @override
  State<HistoryRefresh> createState() => _HistoryRefreshState();
}

class _HistoryRefreshState extends State<HistoryRefresh> {
  RefreshIndicatorStatus? _status;

  @override
  Widget build(BuildContext context) {
    final busy =
        widget.isRefreshing || _status == RefreshIndicatorStatus.refresh;
    final pulling =
        _status == RefreshIndicatorStatus.drag ||
        _status == RefreshIndicatorStatus.armed;
    return Column(
      children: [
        if (busy || pulling)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Semantics(
              liveRegion: true,
              child: Column(
                children: [
                  if (busy)
                    const AppLoadingIndicator()
                  else
                    Icon(
                      Icons.arrow_downward,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  const AppGap(extent: AppSpacing.xs),
                  Text(
                    busy
                        ? 'Refreshing...'
                        : _status == RefreshIndicatorStatus.armed
                        ? 'Release to refresh'
                        : 'Pull to refresh',
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: RefreshIndicator.noSpinner(
            onRefresh: widget.onRefresh,
            onStatusChange: (status) {
              if (mounted) setState(() => _status = status);
            },
            child: widget.child,
          ),
        ),
      ],
    );
  }
}
