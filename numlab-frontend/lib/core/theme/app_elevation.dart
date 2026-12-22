import 'package:flutter/material.dart';

abstract final class AppElevation {
  static const double flat = 0;
  static const double raised = 2;
  static const double overlay = 8;

  static Color shadow(Brightness brightness) => brightness == Brightness.dark
      ? const Color(0x66000000)
      : const Color(0x18062D40);

  static List<BoxShadow> shadows(Brightness brightness) => [
    BoxShadow(
      color: shadow(brightness),
      offset: const Offset(0, raised),
      blurRadius: overlay,
    ),
  ];
}
