import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/explanations/presentation/widgets/explanation_content.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Shared, truthful progress for the first byte and subsequent streamed content.
class ExplanationProgress extends StatelessWidget {
  const ExplanationProgress({
    this.partialText = '',
    this.isSlow = false,
    super.key,
  });
  final String partialText;
  final bool isSlow;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Row(
        children: [
          AppLoadingIndicator(
            key: Key('explanation_loading_indicator'),
            label: 'Generating AI explanation...',
          ),
          AppGap(axis: Axis.horizontal),
          Expanded(child: Text('Generating AI explanation...')),
        ],
      ),
      const AppGap(),
      if (partialText.isEmpty)
        Semantics(
          label: 'Preparing your explanation',
          child: ExcludeSemantics(
            child: Column(
              key: const Key('explanation_skeleton'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final fraction in [1.0, .85, .95, .6])
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: FractionallySizedBox(
                      widthFactor: fraction,
                      child: Container(
                        height: 14,
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: .08),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        )
      else
        ExplanationContent(
          content: partialText,
          isStreaming: true,
          key: const Key('explanation_streaming_text'),
        ),
      const AppGap(),
      const Text(
        'You can continue to inspect Results and Graph while the explanation is generated.',
      ),
      if (isSlow && partialText.isEmpty) ...[
        const AppGap(),
        const AppNotice(
          key: Key('explanation_slow_message'),
          status: AppStatus.info,
          message: 'The AI is taking longer to respond. Please keep waiting.',
        ),
      ],
    ],
  );
}
