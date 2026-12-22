import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Outer bezel padding around a token card's clipped Scryfall artwork.
EdgeInsets tokenCardFramePadding(AppThemePalette palette) {
  return switch (palette.playmatStyle) {
    PlaymatStyle.neopreneBronze => const EdgeInsets.all(3.5),
    PlaymatStyle.linenOldBorder => const EdgeInsets.all(3.5),
    PlaymatStyle.carbonMatrix => const EdgeInsets.all(3.0),
    PlaymatStyle.orbitalAlloy => const EdgeInsets.all(3.0),
  };
}

/// Builds the outer physical card-frame bezel decoration matching [palette]
/// with tabletop drop shadows instead of neon blur-glows.
BoxDecoration buildTokenCardFrameDecoration({
  required AppThemePalette palette,
  required Color manaAccent,
  required bool isTapped,
}) {
  final outerRadius = BorderRadius.circular(16);

  return switch (palette.playmatStyle) {
    PlaymatStyle.neopreneBronze => BoxDecoration(
        borderRadius: outerRadius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isTapped
              ? const [Color(0xFFC69C4E), Color(0xFF7D5D2B), Color(0xFFB8924A)]
              : const [Color(0xFF9C7A42), Color(0xFF5B4321), Color(0xFF8A6A35)],
        ),
        border: Border.all(
          color: isTapped
              ? const Color(0xFFF2D99D).withValues(alpha: 0.90)
              : const Color(0xFFD9B872).withValues(alpha: 0.45),
          width: isTapped ? 1.4 : 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.58),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
    PlaymatStyle.linenOldBorder => BoxDecoration(
        borderRadius: outerRadius,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF0E4C8), Color(0xFFD9C49B)],
        ),
        border: Border.all(
          color: isTapped
              ? const Color(0xFF8C2D19)
              : const Color(0xFF4A351E),
          width: isTapped ? 2.0 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF302212).withValues(alpha: 0.28),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
    PlaymatStyle.carbonMatrix => BoxDecoration(
        borderRadius: outerRadius,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF283240), Color(0xFF141A22), Color(0xFF222B37)],
        ),
        border: Border.all(
          color: isTapped
              ? palette.primaryAccent.withValues(alpha: 0.90)
              : manaAccent.withValues(alpha: 0.55),
          width: isTapped ? 1.6 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.62),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
    PlaymatStyle.orbitalAlloy => BoxDecoration(
        borderRadius: outerRadius,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFFFF), Color(0xFFDCE3EC), Color(0xFFCBD5E1)],
        ),
        border: Border.all(
          color: isTapped
              ? palette.primaryAccent
              : const Color(0xFF94A3B8).withValues(alpha: 0.85),
          width: isTapped ? 1.8 : 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.16),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
  };
}

/// GPU-cached woven / tactical playmat backdrop wrapping the battlefield.
class PlaymatBackground extends StatelessWidget {
  const PlaymatBackground({
    super.key,
    required this.palette,
    required this.child,
    this.showPerimeter = true,
  });

  final AppThemePalette palette;
  final Widget child;
  final bool showPerimeter;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _PlaymatPainter(
                palette: palette,
                showPerimeter: showPerimeter,
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _PlaymatPainter extends CustomPainter {
  const _PlaymatPainter({
    required this.palette,
    required this.showPerimeter,
  });

  final AppThemePalette palette;
  final bool showPerimeter;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // Base fill
    canvas.drawRect(rect, Paint()..color = palette.background);

    switch (palette.playmatStyle) {
      case PlaymatStyle.neopreneBronze:
        _paintNeopreneBronze(canvas, size, rect);
      case PlaymatStyle.linenOldBorder:
        _paintLinenOldBorder(canvas, size, rect);
      case PlaymatStyle.carbonMatrix:
        _paintCarbonMatrix(canvas, size, rect);
      case PlaymatStyle.orbitalAlloy:
        _paintOrbitalAlloy(canvas, size, rect);
    }
  }

  void _paintNeopreneBronze(Canvas canvas, Size size, Rect rect) {
    // Soft overhead warm tabletop spotlight
    final spot = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.35),
        radius: 1.05,
        colors: [
          const Color(0xFFD2B278).withValues(alpha: 0.10),
          Colors.transparent,
        ],
      ).createShader(rect);
    canvas.drawRect(rect, spot);

    // Basketweave twill diagonals
    const step = 10.0;
    final maxDim = size.width + size.height;
    final lightWeave = Paint()
      ..color = Colors.white.withValues(alpha: 0.026)
      ..strokeWidth = 2.0;
    final darkWeave = Paint()
      ..color = Colors.black.withValues(alpha: 0.28)
      ..strokeWidth = 2.0;

    for (var d = -size.height; d < maxDim; d += step) {
      canvas.drawLine(Offset(d, 0), Offset(d + size.height, size.height), lightWeave);
      canvas.drawLine(Offset(d, size.height), Offset(d + size.height, 0), darkWeave);
    }

    if (showPerimeter && size.width > 40 && size.height > 40) {
      _drawDashedRoundedRect(
        canvas,
        rect.deflate(6),
        radius: 14,
        color: palette.stitchColor.withValues(alpha: 0.42),
        strokeWidth: 1.3,
        dashLength: 7,
        gapLength: 5,
      );
    }
  }

  void _paintLinenOldBorder(Canvas canvas, Size size, Rect rect) {
    // Warm sunlit parchment vignette
    final highlight = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.4),
        radius: 1.0,
        colors: [
          const Color(0xFFFFFCF0).withValues(alpha: 0.45),
          const Color(0xFF5C4428).withValues(alpha: 0.10),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, highlight);

    // Warp and weft woven linen threads
    final weft = Paint()
      ..color = const Color(0xFF5C462C).withValues(alpha: 0.065)
      ..strokeWidth = 1.0;
    final warpLight = Paint()
      ..color = const Color(0xFFFFFAEC).withValues(alpha: 0.24)
      ..strokeWidth = 1.0;
    final warpDark = Paint()
      ..color = const Color(0xFF5C462C).withValues(alpha: 0.05)
      ..strokeWidth = 1.0;

    for (var y = 0.0; y < size.height; y += 5.0) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), weft);
    }
    for (var x = 0.0; x < size.width; x += 6.0) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), warpLight);
      canvas.drawLine(Offset(x + 2, 0), Offset(x + 2, size.height), warpDark);
    }

    if (showPerimeter && size.width > 40 && size.height > 40) {
      _drawDashedRoundedRect(
        canvas,
        rect.deflate(6),
        radius: 14,
        color: palette.stitchColor.withValues(alpha: 0.48),
        strokeWidth: 1.3,
        dashLength: 7,
        gapLength: 5,
      );
    }
  }

  void _paintCarbonMatrix(Canvas canvas, Size size, Rect rect) {
    // Cool ambient overhead sheen
    final sheen = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.35),
        radius: 1.05,
        colors: [
          const Color(0xFF38BDF8).withValues(alpha: 0.075),
          Colors.transparent,
        ],
      ).createShader(rect);
    canvas.drawRect(rect, sheen);

    // Carbon micro-weave cross-hatch
    final gridLight = Paint()
      ..color = Colors.white.withValues(alpha: 0.025)
      ..strokeWidth = 1.0;
    final gridDark = Paint()
      ..color = Colors.black.withValues(alpha: 0.32)
      ..strokeWidth = 1.0;

    for (var y = 0.0; y < size.height; y += 6.0) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridDark);
    }
    for (var x = 0.0; x < size.width; x += 6.0) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridLight);
    }

    // Subtle center compass reticle
    if (showPerimeter && size.width > 120 && size.height > 120) {
      final center = rect.center;
      final r = math.min(size.width, size.height) * 0.24;
      final reticlePaint = Paint()
        ..color = palette.primaryAccent.withValues(alpha: 0.06)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawCircle(center, r, reticlePaint);
      canvas.drawCircle(center, r * 0.62, reticlePaint);
      canvas.drawLine(
        Offset(center.dx - r * 1.18, center.dy),
        Offset(center.dx + r * 1.18, center.dy),
        reticlePaint,
      );
      canvas.drawLine(
        Offset(center.dx, center.dy - r * 1.18),
        Offset(center.dx, center.dy + r * 1.18),
        reticlePaint,
      );

      // Precision chamfered corner HUD brackets
      _drawCornerBrackets(
        canvas,
        rect.deflate(7),
        length: 18,
        color: palette.primaryAccent.withValues(alpha: 0.38),
        strokeWidth: 1.4,
      );
    }
  }

  void _paintOrbitalAlloy(Canvas canvas, Size size, Rect rect) {
    final wash = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: 0.38),
          const Color(0xFF94A3B8).withValues(alpha: 0.12),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, wash);

    // Aerospace hairline grid
    final grid = Paint()
      ..color = const Color(0xFF0F172A).withValues(alpha: 0.045)
      ..strokeWidth = 0.9;
    const step = 18.0;
    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    if (showPerimeter && size.width > 40 && size.height > 40) {
      _drawCornerBrackets(
        canvas,
        rect.deflate(7),
        length: 16,
        color: palette.primaryAccent.withValues(alpha: 0.34),
        strokeWidth: 1.3,
      );
    }
  }

  void _drawDashedRoundedRect(
    Canvas canvas,
    Rect rect, {
    required double radius,
    required Color color,
    required double strokeWidth,
    required double dashLength,
    required double gapLength,
  }) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + gapLength;
      }
    }
  }

  void _drawCornerBrackets(
    Canvas canvas,
    Rect r, {
    required double length,
    required Color color,
    required double strokeWidth,
  }) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.square;

    // Top-left
    canvas.drawLine(r.topLeft, r.topLeft + Offset(length, 0), paint);
    canvas.drawLine(r.topLeft, r.topLeft + Offset(0, length), paint);
    // Top-right
    canvas.drawLine(r.topRight, r.topRight + Offset(-length, 0), paint);
    canvas.drawLine(r.topRight, r.topRight + Offset(0, length), paint);
    // Bottom-left
    canvas.drawLine(r.bottomLeft, r.bottomLeft + Offset(length, 0), paint);
    canvas.drawLine(r.bottomLeft, r.bottomLeft + Offset(0, -length), paint);
    // Bottom-right
    canvas.drawLine(r.bottomRight, r.bottomRight + Offset(-length, 0), paint);
    canvas.drawLine(r.bottomRight, r.bottomRight + Offset(0, -length), paint);
  }

  @override
  bool shouldRepaint(covariant _PlaymatPainter oldDelegate) {
    return oldDelegate.palette != palette ||
        oldDelegate.showPerimeter != showPerimeter;
  }
}

/// Non-interactive corner ornaments, mana accent rail, and inner rule drawn
/// cleanly inside a [TokenStackCard] frame without obscuring Scryfall artwork.
class TokenCardFrameOverlay extends StatelessWidget {
  const TokenCardFrameOverlay({
    super.key,
    required this.palette,
    required this.manaAccent,
    required this.isTapped,
  });

  final AppThemePalette palette;
  final Color manaAccent;
  final bool isTapped;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _TokenCardFrameOverlayPainter(
          palette: palette,
          manaAccent: manaAccent,
          isTapped: isTapped,
        ),
      ),
    );
  }
}

class _TokenCardFrameOverlayPainter extends CustomPainter {
  const _TokenCardFrameOverlayPainter({
    required this.palette,
    required this.manaAccent,
    required this.isTapped,
  });

  final AppThemePalette palette;
  final Color manaAccent;
  final bool isTapped;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    switch (palette.playmatStyle) {
      case PlaymatStyle.neopreneBronze:
        // Thin mana accent bar across top inner edge
        canvas.drawRect(
          Rect.fromLTWH(0, 0, size.width, 2.5),
          Paint()..color = manaAccent.withValues(alpha: 0.90),
        );
        // Inner metallic hairline
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect.deflate(1), const Radius.circular(11.5)),
          Paint()
            ..color = const Color(0xFFE5C16C).withValues(alpha: 0.25)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        );
        // 4 brass corner rivets
        final rivetPaint = Paint()
          ..color = const Color(0xFFF2D99D).withValues(alpha: 0.82);
        const inset = 6.5;
        canvas.drawCircle(const Offset(inset, inset + 1.5), 1.8, rivetPaint);
        canvas.drawCircle(
          Offset(size.width - inset, inset + 1.5),
          1.8,
          rivetPaint,
        );
        canvas.drawCircle(
          Offset(inset, size.height - inset),
          1.8,
          rivetPaint,
        );
        canvas.drawCircle(
          Offset(size.width - inset, size.height - inset),
          1.8,
          rivetPaint,
        );

      case PlaymatStyle.linenOldBorder:
        // Sepia inner double-rule frame
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect.deflate(0.8), const Radius.circular(11)),
          Paint()
            ..color = const Color(0xFF4A351E).withValues(alpha: 0.85)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect.deflate(3.2), const Radius.circular(9)),
          Paint()
            ..color = const Color(0xFFF4ECDA).withValues(alpha: 0.48)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        );
        // 4 subtle corner flourishes
        _drawCornerTicks(
          canvas,
          rect.deflate(5),
          length: 9,
          color: const Color(0xFF4A351E).withValues(alpha: 0.72),
          strokeWidth: 1.2,
        );

      case PlaymatStyle.carbonMatrix:
        // Crisp optical mana rail
        canvas.drawRect(
          Rect.fromLTWH(0, 0, size.width, 2.0),
          Paint()..color = manaAccent.withValues(alpha: 0.85),
        );
        // 4 precision tactical HUD corner brackets
        _drawCornerTicks(
          canvas,
          rect.deflate(4),
          length: 11,
          color: (isTapped ? palette.primaryAccent : manaAccent)
              .withValues(alpha: 0.65),
          strokeWidth: 1.4,
        );

      case PlaymatStyle.orbitalAlloy:
        // Clean cobalt/mana rail
        canvas.drawRect(
          Rect.fromLTWH(0, 0, size.width, 2.0),
          Paint()..color = manaAccent.withValues(alpha: 0.88),
        );
        // 4 minimal aerospace corner ticks
        _drawCornerTicks(
          canvas,
          rect.deflate(4),
          length: 9,
          color: palette.primaryAccent.withValues(alpha: 0.52),
          strokeWidth: 1.2,
        );
    }
  }

  void _drawCornerTicks(
    Canvas canvas,
    Rect r, {
    required double length,
    required Color color,
    required double strokeWidth,
  }) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawLine(r.topLeft, r.topLeft + Offset(length, 0), paint);
    canvas.drawLine(r.topLeft, r.topLeft + Offset(0, length), paint);
    canvas.drawLine(r.topRight, r.topRight + Offset(-length, 0), paint);
    canvas.drawLine(r.topRight, r.topRight + Offset(0, length), paint);
    canvas.drawLine(r.bottomLeft, r.bottomLeft + Offset(length, 0), paint);
    canvas.drawLine(r.bottomLeft, r.bottomLeft + Offset(0, -length), paint);
    canvas.drawLine(r.bottomRight, r.bottomRight + Offset(-length, 0), paint);
    canvas.drawLine(r.bottomRight, r.bottomRight + Offset(0, -length), paint);
  }

  @override
  bool shouldRepaint(covariant _TokenCardFrameOverlayPainter oldDelegate) {
    return oldDelegate.palette != palette ||
        oldDelegate.manaAccent != manaAccent ||
        oldDelegate.isTapped != isTapped;
  }
}
