import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/shared/widgets/feedback/app_notice.dart';

/// Explicitly opt-in feedback. Existing solver/report snackbars are unchanged.
SnackBar appFeedbackSnackBar(
  BuildContext context, {
  required AppStatus status,
  required String message,
}) {
  final theme = Theme.of(context);
  final tone = AppSemanticColors.of(context).status(status);
  return SnackBar(
    behavior: SnackBarBehavior.floating,
    backgroundColor: tone.background,
    showCloseIcon: true,
    closeIconColor: tone.foreground,
    content: Row(
      children: [
        ExcludeSemantics(
          child: Icon(AppNotice.iconFor(status), color: tone.foreground),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(color: tone.foreground),
          ),
        ),
      ],
    ),
  );
}
