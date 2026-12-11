import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';

/// A non-interactive vector mesh behind content, without affecting its layout.
///
/// Colors resolve from the current scheme unless explicitly supplied by a theme.
class AppWaveBackground extends StatelessWidget {
  const AppWaveBackground({
    required this.child,
    this.height = AppWaveTokens.headerHeight,
    this.alignment = Alignment.topCenter,
    this.primaryColor,
    this.secondaryColor,
    this.opacity,
    this.mirrored = false,
    super.key,
  }) : assert(height >= 0, 'Wave height must be non-negative'),
       assert(
         opacity == null || (opacity >= 0 && opacity <= 1),
         'Wave opacity must be between zero and one',
       );

  final Widget child;
  final double height;
  final Alignment alignment;
  final Color? primaryColor;
  final Color? secondaryColor;
  final double? opacity;
  final bool mirrored;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: ClipRect(
                child: Align(
                  alignment: alignment,
                  child: SizedBox(
                    width: double.infinity,
                    height: height,
                    child: CustomPaint(
                      painter: _WavePainter(
                        primary: primaryColor ?? scheme.primary,
                        secondary: secondaryColor ?? scheme.primaryContainer,
                        opacity:
                            opacity ??
                            (scheme.brightness == Brightness.dark
                                ? AppWaveTokens.darkOpacity
                                : AppWaveTokens.lightOpacity),
                        mirrored: mirrored,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _WavePainter extends CustomPainter {
  const _WavePainter({
    required this.primary,
    required this.secondary,
    required this.opacity,
    required this.mirrored,
  });

  final Color primary;
  final Color secondary;
  final double opacity;
  final bool mirrored;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = primary.withValues(alpha: opacity),
    );
    if (mirrored) {
      canvas
        ..translate(0, size.height)
        ..scale(1, -1);
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppDimensions.border / 2
      ..shader = LinearGradient(
        colors: [
          primary,
          secondary,
          primary,
        ],
      ).createShader(Offset.zero & size);
    // Normalized control points describe the same mesh at every viewport size.
    for (var strand = 0; strand < 28; strand++) {
      final t = strand / 27;
      final path = Path()
        ..moveTo(0, size.height * (0.12 + t * 0.38))
        ..cubicTo(
          size.width * 0.26,
          size.height * (0.22 + t * 0.9),
          size.width * 0.48,
          size.height * (1.05 - t * 0.35),
          size.width * 0.7,
          size.height * (0.55 - t * 0.25),
        )
        ..cubicTo(
          size.width * 0.87,
          size.height * (0.05 + t * 0.2),
          size.width * 0.94,
          size.height * (0.08 + t * 0.3),
          size.width,
          size.height * (0.02 + t * 0.48),
        );
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WavePainter oldDelegate) =>
      primary != oldDelegate.primary ||
      secondary != oldDelegate.secondary ||
      opacity != oldDelegate.opacity ||
      mirrored != oldDelegate.mirrored;
}
