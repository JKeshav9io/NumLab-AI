import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_dimensions.dart';
import 'package:numlab_frontend/core/theme/app_motion.dart';
import 'package:numlab_frontend/core/theme/app_spacing.dart';
import 'package:numlab_frontend/shared/widgets/buttons/app_icon_button.dart';

class AppBottomSheet extends StatelessWidget {
  const AppBottomSheet({
    required this.title,
    required this.child,
    this.onClose,
    this.closeLabel = 'Close',
    super.key,
  });

  final String title;
  final Widget child;
  final VoidCallback? onClose;
  final String closeLabel;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: AppSpacing.card,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
            if (onClose != null)
              AppIconButton(
                icon: Icons.close,
                tooltip: closeLabel,
                onPressed: onClose,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        child,
      ],
    ),
  );
}

Future<T?> showAppBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
  bool enableDrag = true,
  bool useRootNavigator = false,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: isDismissible,
  enableDrag: enableDrag,
  useRootNavigator: useRootNavigator,
  constraints: const BoxConstraints(maxWidth: AppDimensions.sheetWidth),
  sheetAnimationStyle: AppMotion.style(context),
  builder: (sheetContext) => Padding(
    padding: EdgeInsets.only(
      bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
    ),
    child: SafeArea(top: false, child: builder(sheetContext)),
  ),
);
