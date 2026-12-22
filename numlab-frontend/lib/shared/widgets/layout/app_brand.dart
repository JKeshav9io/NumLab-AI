import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/shared/widgets/layout/app_spacing_widgets.dart';

class AppBrand extends StatelessWidget {
  const AppBrand({this.compact = false, super.key});
  final bool compact;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (!compact)
        ExcludeSemantics(
          child: Text(
            '\u222b',
            style: Theme.of(context).textTheme.displayMedium?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
      Text(
        'NumLab AI',
        style: compact
            ? Theme.of(context).textTheme.titleLarge
            : Theme.of(context).textTheme.headlineSmall,
      ),
      const AppGap(extent: AppSpacing.xs),
      if (!compact)
        Text(
          'Your mathematics problem solver',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
    ],
  );
}
