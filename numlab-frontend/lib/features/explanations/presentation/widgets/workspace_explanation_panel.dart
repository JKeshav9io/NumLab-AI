import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/explanations/domain/entities/ai_explanation_result.dart';
import 'package:numlab_frontend/features/explanations/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/explanations/presentation/widgets/explanation_content.dart';
import 'package:numlab_frontend/features/explanations/presentation/widgets/explanation_progress.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// State-driven presentation only. The existing owner supplies explicit requests.
class WorkspaceExplanationPanel extends StatelessWidget {
  const WorkspaceExplanationPanel({
    required this.state,
    required this.onRequest,
    super.key,
  });
  final ExplanationState state;
  final VoidCallback? onRequest;

  @override
  Widget build(BuildContext context) => AppSection(
    title: 'AI explanation',
    subtitle:
        'Understand the method and the solver’s result. AI explains; the numerical algorithm computes.',
    child: AppCard(
      key: const Key('solver_ai_explanation_container'),
      child: switch (state) {
        ExplanationInitial() => AppStatePanel(
          title: 'Understand this solution',
          message: onRequest == null
              ? 'AI explanations are unavailable in this environment. Your numerical result remains available.'
              : 'Get an explanation of the concepts, method and steps in plain language.',
          icon: Icons.auto_awesome,
          action: AppButton(
            key: const Key('explain_with_ai_button'),
            label: 'Generate explanation',
            icon: Icons.auto_awesome,
            onPressed: onRequest,
          ),
        ),
        ExplanationLoading(:final isSlow, :final partialText) =>
          ExplanationProgress(isSlow: isSlow, partialText: partialText),
        ExplanationSuccess(:final explanation) => _ExplanationSuccess(
          explanation: explanation,
          onRequest: onRequest,
        ),
        ExplanationFailure() => Column(
          key: const Key('explanation_failure_view'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if ((state as ExplanationFailure).partialText.isNotEmpty) ...[
              ExplanationContent(
                content: (state as ExplanationFailure).partialText,
              ),
              const AppGap(),
            ],
            AppNotice(
              key: const Key('explanation_error_message'),
              title: 'Could not generate explanation',
              status: AppStatus.error,
              message: (state as ExplanationFailure).message,
            ),
            const AppGap(),
            const Text(
              'Your numerical result and graph are still available. Retry when you are ready.',
            ),
            if ((state as ExplanationFailure).isRateLimit) ...[
              const AppGap(),
              const Text(
                'AI explanation limit reached.',
                key: Key('explanation_rate_limit_message'),
              ),
              Text(
                (state as ExplanationFailure).retryAfterSeconds != null
                    ? 'The server asked you to wait ${(state as ExplanationFailure).retryAfterSeconds} seconds before retrying.'
                    : 'Please wait before retrying. No retry time was provided.',
                key: const Key('explanation_cooldown_message'),
              ),
            ],
            const AppGap(),
            AppButton(
              key: const Key('explanation_retry_button'),
              label: 'Retry',
              icon: Icons.refresh,
              variant: AppButtonVariant.outlined,
              onPressed: onRequest,
            ),
          ],
        ),
      },
    ),
  );
}

class _ExplanationSuccess extends StatelessWidget {
  const _ExplanationSuccess({
    required this.explanation,
    required this.onRequest,
  });
  final AiExplanationResult explanation;
  final VoidCallback? onRequest;

  @override
  Widget build(BuildContext context) => Column(
    key: const Key('explanation_success_view'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ExplanationContent(
        key: const Key('solver_ai_explanation_text'),
        content: explanation.explanation,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      if (explanation.explanation.trim().isEmpty) ...[
        const AppGap(),
        AppButton(
          key: const Key('explanation_retry_button'),
          label: 'Retry',
          icon: Icons.refresh,
          variant: AppButtonVariant.outlined,
          onPressed: onRequest,
        ),
      ],
      const AppGap(),
      const Text(
        'Explanation complete.',
        key: Key('explanation_complete_message'),
      ),
    ],
  );
}
