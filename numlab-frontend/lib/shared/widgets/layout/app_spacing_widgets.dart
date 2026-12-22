import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_spacing.dart';

class AppGap extends StatelessWidget {
  const AppGap({
    this.extent = AppSpacing.md,
    this.axis = Axis.vertical,
    super.key,
  });

  final double extent;
  final Axis axis;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: axis == Axis.horizontal ? extent : null,
    height: axis == Axis.vertical ? extent : null,
  );
}

class AppDivider extends StatelessWidget {
  const AppDivider({this.spacing = AppSpacing.md, super.key});

  final double spacing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: spacing),
    child: const Divider(),
  );
}
