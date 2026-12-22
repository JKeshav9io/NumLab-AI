import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_dimensions.dart';
import 'package:numlab_frontend/core/theme/app_motion.dart';

/// No timers or operation state. Reduced motion uses a static status icon.
class AppLoadingIndicator extends StatelessWidget {
  const AppLoadingIndicator({
    this.label = 'Loading',
    this.size = AppDimensions.icon,
    this.color,
    super.key,
  });

  final String label;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    liveRegion: true,
    child: ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: AppMotion.reduced(context)
            ? Icon(Icons.hourglass_top, size: size, color: color)
            : CircularProgressIndicator(
                strokeWidth: AppDimensions.progressStroke,
                color: color,
              ),
      ),
    ),
  );
}
