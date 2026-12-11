import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Static, semantic-once placeholders follow the actual hero/actions/recent rows.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    key: const Key('home_loading_skeleton'),
    label: 'Loading recent calculations',
    liveRegion: true,
    child: ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: 1 / 3,
                  child: _Bone(height: AppSpacing.sm),
                ),
                AppGap(extent: AppSpacing.sm),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: 2 / 3,
                  child: _Bone(height: AppSpacing.lg),
                ),
                AppGap(extent: AppSpacing.sm),
                _Bone(height: AppSpacing.sm),
                AppGap(extent: AppSpacing.xs),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: 3 / 4,
                  child: _Bone(height: AppSpacing.sm),
                ),
                AppGap(),
                _Bone(height: AppDimensions.touchTarget, pill: true),
              ],
            ),
          ),
          const AppGap(),
          Row(
            children: [
              for (var tile = 0; tile < 3; tile++)
                const Expanded(
                  child: AppCard(
                    padding: AppSpacing.control,
                    child: Column(
                      children: [
                        SizedBox(
                          width: AppDimensions.icon,
                          child: _Bone(height: AppDimensions.icon, pill: true),
                        ),
                        AppGap(extent: AppSpacing.sm),
                        _Bone(height: AppSpacing.sm),
                        AppGap(extent: AppSpacing.xs),
                        _Bone(height: AppSpacing.sm),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const AppGap(extent: AppSpacing.lg),
          const FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: 1 / 3,
            child: _Bone(height: AppSpacing.md),
          ),
          const AppGap(),
          for (var row = 0; row < 5; row++)
            const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.xs),
              child: AppCard(
                padding: AppSpacing.control,
                child: Row(
                  children: [
                    SizedBox(
                      width: AppDimensions.touchTarget,
                      child: _Bone(height: AppDimensions.touchTarget),
                    ),
                    AppGap(axis: Axis.horizontal, extent: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: 3 / 4,
                            child: _Bone(height: AppSpacing.compact),
                          ),
                          AppGap(extent: AppSpacing.sm),
                          FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: 1 / 2,
                            child: _Bone(height: AppSpacing.sm),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _Bone extends StatelessWidget {
  const _Bone({required this.height, this.pill = false});
  final double height;
  final bool pill;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: pill ? AppRadii.pill : AppRadii.control,
      ),
    ),
  );
}
