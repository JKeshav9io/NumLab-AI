import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_dimensions.dart';
import 'package:numlab_frontend/core/theme/app_motion.dart';
import 'package:numlab_frontend/core/theme/app_spacing.dart';

/// Controlled selection; the component never stores or changes a domain value.
class AppSegmentedControl<T> extends StatelessWidget {
  const AppSegmentedControl({
    required this.segments,
    required this.value,
    required this.onChanged,
    this.expanded = false,
    super.key,
  });

  final List<ButtonSegment<T>> segments;
  final T value;
  final ValueChanged<T>? onChanged;
  final bool expanded;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final labelWidth =
          (constraints.maxWidth -
                  AppSpacing.control.horizontal -
                  AppDimensions.icon -
                  AppSpacing.sm -
                  AppDimensions.focusBorder * 2)
              .clamp(AppDimensions.touchTarget, double.infinity);
      if (expanded && constraints.hasBoundedWidth) {
        const padding = EdgeInsets.all(AppSpacing.compact);
        var segmentWidth = AppDimensions.touchTarget;
        for (final segment in segments) {
          final label = segment.label;
          if (label is Text) {
            final painter = TextPainter(
              text: TextSpan(
                text: label.data,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              textDirection: Directionality.of(context),
              textScaler: MediaQuery.textScalerOf(context),
            )..layout();
            final width = painter.width.ceilToDouble() + padding.horizontal;
            if (width > segmentWidth) segmentWidth = width;
            painter.dispose();
          }
        }
        segmentWidth = segmentWidth.clamp(
          AppDimensions.touchTarget,
          constraints.maxWidth.clamp(
            AppDimensions.touchTarget,
            double.infinity,
          ),
        );
        final width = (segmentWidth * segments.length).clamp(
          constraints.maxWidth,
          double.infinity,
        );
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: SegmentedButton<T>(
              expandedInsets: EdgeInsets.zero,
              segments: [
                for (final segment in segments)
                  ButtonSegment<T>(
                    value: segment.value,
                    enabled: segment.enabled,
                    icon: segment.icon,
                    tooltip: segment.tooltip,
                    label: segment.label == null
                        ? null
                        : ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: segmentWidth - padding.horizontal,
                            ),
                            child: segment.label,
                          ),
                  ),
              ],
              selected: {value},
              showSelectedIcon: false,
              onSelectionChanged: onChanged == null
                  ? null
                  : (values) => onChanged!(values.single),
              style: ButtonStyle(
                padding: const WidgetStatePropertyAll(padding),
                animationDuration: AppMotion.duration(
                  context,
                  AppMotion.selection,
                ),
              ),
            ),
          ),
        );
      }
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SegmentedButton<T>(
          segments: [
            for (final segment in segments)
              ButtonSegment<T>(
                value: segment.value,
                enabled: segment.enabled,
                icon: segment.icon,
                tooltip: segment.tooltip,
                label: segment.label == null
                    ? null
                    : ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: labelWidth),
                        child: segment.label,
                      ),
              ),
          ],
          selected: {value},
          onSelectionChanged: onChanged == null
              ? null
              : (values) => onChanged!(values.single),
          showSelectedIcon: false,
          style: ButtonStyle(
            animationDuration: AppMotion.duration(context, AppMotion.selection),
          ),
        ),
      );
    },
  );
}
