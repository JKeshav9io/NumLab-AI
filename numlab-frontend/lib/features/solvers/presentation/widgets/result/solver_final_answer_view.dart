import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_colors.dart';
import 'package:numlab_frontend/core/theme/app_spacing.dart';
import 'package:numlab_frontend/core/theme/app_typography.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_number_formatter.dart';

/// Reusable generic view for displaying the `finalAnswer` payload across all 27 solvers.
class SolverFinalAnswerView extends StatelessWidget {
  const SolverFinalAnswerView({
    required this.finalAnswer,
    super.key,
  });

  final Map<String, dynamic> finalAnswer;

  static String formatValue(dynamic value) =>
      ResultNumberFormatter.format(value);

  static String formatKeyLabel(String key) =>
      ResultNumberFormatter.formatKeyLabel(key);

  @override
  Widget build(BuildContext context) {
    if (finalAnswer.isEmpty) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      key: const Key('solver_final_answer_section'),
      margin: const EdgeInsets.only(top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Final Results',
            style: AppTypography.titleMedium.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Container(
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : AppColors.lightCard,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: finalAnswer.length,
              separatorBuilder: (context, index) => const Divider(
                height: 1,
                indent: AppSpacing.md,
                endIndent: AppSpacing.md,
              ),
              itemBuilder: (context, index) {
                final entry = finalAnswer.entries.elementAt(index);
                final formattedKey = formatKeyLabel(entry.key);
                final formattedVal = formatValue(entry.value);
                final isMultiline = formattedVal.contains('\n');

                return Padding(
                  key: Key('final_answer_${entry.key}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: isMultiline
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              formattedKey,
                              style: AppTypography.bodyMedium.copyWith(
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              formattedVal,
                              style: AppTypography.codeMono.copyWith(
                                fontSize: 13,
                              ),
                            ),
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 4,
                              child: Text(
                                formattedKey,
                                style: AppTypography.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              flex: 6,
                              child: Text(
                                formattedVal,
                                textAlign: TextAlign.end,
                                style: AppTypography.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
