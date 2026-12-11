import 'package:flutter/material.dart';

abstract final class AppMotion {
  static const Duration feedback = Duration(milliseconds: 100);
  static const Duration selection = Duration(milliseconds: 150);
  static const Duration standard = Duration(milliseconds: 200);
  static const Curve curve = Curves.easeOutCubic;

  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context) ||
      MediaQuery.accessibleNavigationOf(context);

  static Duration duration(BuildContext context, [Duration value = standard]) =>
      reduced(context) ? Duration.zero : value;

  static AnimationStyle style(BuildContext context) => AnimationStyle(
    duration: duration(context),
    reverseDuration: duration(context),
    curve: curve,
    reverseCurve: curve,
  );
}

/// Uses the route's existing animation without altering routes or their state.
class AppPageTransitionsBuilder extends PageTransitionsBuilder {
  const AppPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => AppMotion.reduced(context)
      ? child
      : FadeTransition(
          opacity: animation.drive(CurveTween(curve: AppMotion.curve)),
          child: child,
        );
}
