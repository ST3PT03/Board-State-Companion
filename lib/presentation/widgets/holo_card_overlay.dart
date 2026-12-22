import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/models/card_finish.dart';

/// Animated holographic foil light-sweep overlay for token cards.
///
/// Features an authentic MTG collector foil presentation:
/// - Reversing sine-wave light sweep that glides back and forth with zero jumps
/// - Vibrant multi-spectral iridescent rainbow colors (Prismatic Foil)
/// - Deep metallic warm amber with bright white specular glints (BSB Gilded Gold)
/// - Subtle starburst micro-sparkles and etched rim highlights along card borders
class HoloCardOverlay extends StatefulWidget {
  const HoloCardOverlay({
    super.key,
    required this.finish,
    this.borderRadius = 16.0,
  });

  final CardFinish finish;
  final double borderRadius;

  @override
  State<HoloCardOverlay> createState() => _HoloCardOverlayState();
}

class _HoloCardOverlayState extends State<HoloCardOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curvedProgress;

  @override
  void initState() {
    super.initState();
    // 4.8s duration oscillating back and forth with sine ease for a calm, authentic foil sweep
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4800),
    )..repeat(reverse: true);

    _curvedProgress = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutSine,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.finish == CardFinish.matte) {
      return const SizedBox.shrink();
    }

    final isGold = widget.finish == CardFinish.gildedGold;

    return IgnorePointer(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: AnimatedBuilder(
          animation: _curvedProgress,
          builder: (context, child) {
            // Sweep progress from -0.35 to 1.35
            final progress = -0.35 + (_curvedProgress.value * 1.70);

            return CustomPaint(
              painter: _HoloFoilPainter(
                progress: progress,
                oscillation: _curvedProgress.value,
                isGold: isGold,
              ),
              size: Size.infinite,
            );
          },
        ),
      ),
    );
  }
}

class _HoloFoilPainter extends CustomPainter {
  _HoloFoilPainter({
    required this.progress,
    required this.oscillation,
    required this.isGold,
  });

  final double progress;
  final double oscillation;
  final bool isGold;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final rect = Offset.zero & size;

    // 1. Subtle Iridescent Ambient Sheen (softLight preserves dark ink & contrast)
    final ambientPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isGold
            ? [
                const Color(0xFFD4AF37).withValues(alpha: 0.03 + 0.02 * oscillation),
                const Color(0xFFFFD54F).withValues(alpha: 0.05),
                const Color(0xFFB8860B).withValues(alpha: 0.03 + 0.02 * (1 - oscillation)),
              ]
            : [
                Colors.cyanAccent.withValues(alpha: 0.03 + 0.02 * oscillation),
                Colors.purpleAccent.withValues(alpha: 0.045),
                Colors.amberAccent.withValues(alpha: 0.03 + 0.02 * (1 - oscillation)),
              ],
      ).createShader(rect)
      ..blendMode = BlendMode.softLight;
    canvas.drawRect(rect, ambientPaint);

    // 2. Focused Moving Diagonal Foil Sweep Band (overlay keeps artwork rich)
    final startX = size.width * progress;
    final startY = -size.height * 0.15;
    final endX = startX + size.width * 0.70;
    final endY = size.height * 1.15;

    final List<Color> colors;
    final List<double> stops;

    if (isGold) {
      // Signature BSB Gilded Gold: Warm metallic amber flare without whiteout
      colors = [
        Colors.transparent,
        const Color(0xFFB8860B).withValues(alpha: 0.08),
        const Color(0xFFD4AF37).withValues(alpha: 0.16),
        const Color(0xFFFFE082).withValues(alpha: 0.24),
        const Color(0xFFFFF3C4).withValues(alpha: 0.26),
        const Color(0xFFFFD54F).withValues(alpha: 0.22),
        const Color(0xFFC5A028).withValues(alpha: 0.15),
        const Color(0xFF8B6508).withValues(alpha: 0.07),
        Colors.transparent,
      ];
      stops = const [0.0, 0.15, 0.32, 0.45, 0.50, 0.55, 0.68, 0.85, 1.0];
    } else {
      // Collector Rainbow Holographic Sheen without over-exposure
      colors = [
        Colors.transparent,
        Colors.cyanAccent.withValues(alpha: 0.11),
        Colors.blueAccent.withValues(alpha: 0.15),
        Colors.purpleAccent.withValues(alpha: 0.19),
        Colors.white.withValues(alpha: 0.24),
        Colors.amberAccent.withValues(alpha: 0.19),
        Colors.lightGreenAccent.withValues(alpha: 0.14),
        Colors.cyanAccent.withValues(alpha: 0.09),
        Colors.transparent,
      ];
      stops = const [0.0, 0.12, 0.28, 0.42, 0.50, 0.58, 0.72, 0.86, 1.0];
    }

    final sweepGradient = LinearGradient(
      begin: Alignment(
        ((startX / size.width) * 2.0) - 1.0,
        ((startY / size.height) * 2.0) - 1.0,
      ),
      end: Alignment(
        ((endX / size.width) * 2.0) - 1.0,
        ((endY / size.height) * 2.0) - 1.0,
      ),
      colors: colors,
      stops: stops,
      tileMode: TileMode.clamp,
    );

    final sweepPaint = Paint()
      ..shader = sweepGradient.createShader(rect)
      ..blendMode = BlendMode.overlay;
    canvas.drawRect(rect, sweepPaint);

    // 3. Diagonal Specular Micro-Glint Streak parallel to the main foil band
    final glintGradient = LinearGradient(
      begin: Alignment(
        (((startX + size.width * 0.28) / size.width) * 2.0) - 1.0,
        ((startY / size.height) * 2.0) - 1.0,
      ),
      end: Alignment(
        (((startX + size.width * 0.42) / size.width) * 2.0) - 1.0,
        ((endY / size.height) * 2.0) - 1.0,
      ),
      colors: [
        Colors.transparent,
        Colors.white.withValues(alpha: isGold ? 0.22 : 0.18),
        Colors.transparent,
      ],
      stops: const [0.0, 0.5, 1.0],
    );
    final glintPaint = Paint()
      ..shader = glintGradient.createShader(rect)
      ..blendMode = BlendMode.softLight;
    canvas.drawRect(rect, glintPaint);

    // 4. Refined Etched Card Rim Highlights (top and bottom card borders)
    final rimPaint = Paint()
      ..shader = LinearGradient(
        colors: isGold
            ? [
                Colors.transparent,
                const Color(0xFFFFD700).withValues(alpha: 0.28),
                Colors.white.withValues(alpha: 0.38),
                const Color(0xFFFFD700).withValues(alpha: 0.28),
                Colors.transparent,
              ]
            : [
                Colors.transparent,
                Colors.cyanAccent.withValues(alpha: 0.26),
                Colors.white.withValues(alpha: 0.36),
                Colors.purpleAccent.withValues(alpha: 0.26),
                Colors.transparent,
              ],
        stops: const [0.0, 0.25, 0.50, 0.75, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, 2.0))
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    // Top rim
    canvas.drawLine(
      const Offset(8, 1.5),
      Offset(math.max(8, size.width - 8), 1.5),
      rimPaint,
    );
    // Bottom rim
    canvas.drawLine(
      Offset(8, size.height - 1.5),
      Offset(math.max(8, size.width - 8), size.height - 1.5),
      rimPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _HoloFoilPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.oscillation != oscillation ||
        oldDelegate.isGold != isGold;
  }
}
