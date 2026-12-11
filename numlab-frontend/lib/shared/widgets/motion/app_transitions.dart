import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_motion.dart';

/// Supply a child key to animate identity changes; no delayed callbacks.
class AppContentTransition extends StatelessWidget {
  const AppContentTransition({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: AppMotion.duration(context),
    switchInCurve: AppMotion.curve,
    switchOutCurve: AppMotion.curve,
    layoutBuilder: (current, previous) => Stack(
      children: [
        for (final child in previous)
          ExcludeSemantics(child: IgnorePointer(child: child)),
        ?current,
      ],
    ),
    child: child,
  );
}

/// The caller controls expansion. Collapsed content has no focus/semantics.
class AppExpandCollapse extends StatelessWidget {
  const AppExpandCollapse({
    required this.expanded,
    required this.child,
    super.key,
  });

  final bool expanded;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: AppMotion.duration(context),
    curve: AppMotion.curve,
    alignment: AlignmentDirectional.topStart,
    child: expanded ? child : const SizedBox.shrink(),
  );
}
