import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

/// Never displays TeX source or parser diagnostics. Wide expressions scroll.
class MathExpression extends StatelessWidget {
  const MathExpression({required this.tex, this.style, super.key});
  final String tex;
  final TextStyle? style;

  static String number(num value) {
    final parts = value.toString().split(RegExp('[eE]'));
    return parts.length == 2
        ? '${parts.first}\\times 10^{${int.parse(parts.last)}}'
        : parts.first;
  }

  @override
  Widget build(BuildContext context) {
    final textStyle = style ?? DefaultTextStyle.of(context).style;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width > 0
            ? MediaQuery.sizeOf(context).width * .85
            : double.infinity,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Math.tex(
          tex,
          textStyle: textStyle,
          onErrorFallback: (_) => const Text('Equation unavailable.'),
        ),
      ),
    );
  }
}
