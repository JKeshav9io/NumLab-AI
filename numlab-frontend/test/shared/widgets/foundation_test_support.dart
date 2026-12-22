import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_theme.dart';

Widget foundationHost(
  Widget child, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
  bool reducedMotion = false,
}) => MaterialApp(
  theme: AppTheme.lightTheme,
  darkTheme: AppTheme.darkTheme,
  themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(textScale),
      disableAnimations: reducedMotion,
    ),
    child: child!,
  ),
  home: Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: child,
    ),
  ),
);
