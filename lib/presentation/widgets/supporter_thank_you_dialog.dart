import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../services/billing/billing_service.dart';

/// Celebratory Thank You popup displayed after a completed support purchase,
/// paired with a one-shot confetti burst launched upward from the bottom edge.
class SupporterThankYouDialog extends StatelessWidget {
  const SupporterThankYouDialog({
    super.key,
    this.productId,
  });

  final String? productId;

  static Future<void> show(BuildContext context, {String? productId}) {
    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}

    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss thank you dialog',
      barrierColor: Colors.black.withValues(alpha: 0.72),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return Stack(
          fit: StackFit.expand,
          children: [
            const IgnorePointer(
              child: _BottomConfettiBurst(),
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: SupporterThankYouDialog(productId: productId),
              ),
            ),
          ],
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutBack,
        );
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.88, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  String _tierThankYouMessage() {
    return switch (productId) {
      BillingProductIds.unlockCoffee4 =>
        'Thanks for the coffee! Your support helps keep Board State Companion free, ad-free, and improving.',
      BillingProductIds.unlockSupporter10 =>
        'Huge thanks for backing indie dev! Your generosity keeps Board State Companion free for everyone.',
      BillingProductIds.subMonthly1 =>
        'Welcome as a monthly Supporter! Thank you for helping power ongoing updates.',
      BillingProductIds.subMonthly5 =>
        'Huge thanks for becoming a Champion! Your ongoing support means the world.',
      _ =>
        'Thank you for supporting Board State Companion! Your generosity helps keep the app free for everyone.',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        key: const ValueKey('supporter-thank-you-dialog'),
        constraints: const BoxConstraints(maxWidth: 420),
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
        decoration: BoxDecoration(
          color: const Color(0xFF181B1E),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: AppTheme.accentGold.withValues(alpha: 0.85),
            width: 1.6,
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.accentGold.withValues(alpha: 0.18),
              blurRadius: 28,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFD4AF37), Color(0xFFFFE082)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.accentGold.withValues(alpha: 0.35),
                    blurRadius: 16,
                  ),
                ],
              ),
              child: const Icon(
                Icons.favorite_rounded,
                color: Colors.black,
                size: 32,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Thank You!',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _tierThankYouMessage(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 14,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.accentGold.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppTheme.accentGold.withValues(alpha: 0.5),
                ),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.verified_rounded,
                    size: 15,
                    color: AppTheme.accentGold,
                  ),
                  SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Your Supporter Badge is now active.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppTheme.accentGold,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            FilledButton(
              key: const ValueKey('thank-you-dismiss-button'),
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.accentGold,
                foregroundColor: Colors.black,
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Back to the Battlefield',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomConfettiBurst extends StatefulWidget {
  const _BottomConfettiBurst();

  @override
  State<_BottomConfettiBurst> createState() => _BottomConfettiBurstState();
}

class _BottomConfettiBurstState extends State<_BottomConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_ConfettiParticle> _particles;

  static const _palette = [
    AppTheme.accentGold,
    Color(0xFFFFE082),
    AppTheme.lotusCyan,
    AppTheme.buffEmerald,
    Colors.pinkAccent,
    Colors.white,
    Color(0xFF9E7BFF),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    final rng = math.Random(42);
    _particles = List<_ConfettiParticle>.generate(56, (i) {
      return _ConfettiParticle(
        startXFraction: 0.12 + rng.nextDouble() * 0.76,
        vxFactor: (rng.nextDouble() - 0.5) * 0.75,
        vyFactor: 0.95 + rng.nextDouble() * 0.70,
        gravityFactor: 1.55 + rng.nextDouble() * 0.55,
        swayAmp: 8.0 + rng.nextDouble() * 14.0,
        swayFreq: 2.0 + rng.nextDouble() * 3.0,
        phase: rng.nextDouble() * math.pi * 2,
        rotationSpeed: (rng.nextDouble() - 0.5) * 14.0,
        width: 7.0 + rng.nextDouble() * 6.0,
        height: 4.5 + rng.nextDouble() * 5.0,
        isCircle: rng.nextDouble() < 0.28,
        color: _palette[i % _palette.length],
        delay: rng.nextDouble() * 0.14,
      );
    });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return const SizedBox.shrink();
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return CustomPaint(
          key: const ValueKey('thank-you-confetti-paint'),
          painter: _ConfettiPainter(
            progress: _controller.value,
            particles: _particles,
          ),
        );
      },
    );
  }
}

class _ConfettiParticle {
  const _ConfettiParticle({
    required this.startXFraction,
    required this.vxFactor,
    required this.vyFactor,
    required this.gravityFactor,
    required this.swayAmp,
    required this.swayFreq,
    required this.phase,
    required this.rotationSpeed,
    required this.width,
    required this.height,
    required this.isCircle,
    required this.color,
    required this.delay,
  });

  final double startXFraction;
  final double vxFactor;
  final double vyFactor;
  final double gravityFactor;
  final double swayAmp;
  final double swayFreq;
  final double phase;
  final double rotationSpeed;
  final double width;
  final double height;
  final bool isCircle;
  final Color color;
  final double delay;
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({
    required this.progress,
    required this.particles,
  });

  final double progress;
  final List<_ConfettiParticle> particles;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final w = size.width;
    final h = size.height;

    for (final p in particles) {
      final t = ((progress - p.delay) / (1.0 - p.delay)).clamp(0.0, 1.0);
      if (t <= 0.0 || t >= 1.0) continue;

      final x = p.startXFraction * w +
          p.vxFactor * w * t +
          math.sin(t * p.swayFreq * math.pi * 2 + p.phase) * p.swayAmp;
      final y = (h + 16) -
          (p.vyFactor * h * t) +
          (0.5 * p.gravityFactor * h * t * t);

      final opacity = t < 0.72 ? 1.0 : ((1.0 - t) / 0.28).clamp(0.0, 1.0);
      paint.color = p.color.withValues(alpha: opacity);

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.phase + t * p.rotationSpeed);
      final tumbleY = math.cos(t * p.rotationSpeed * 1.3 + p.phase).abs().clamp(0.25, 1.0);
      canvas.scale(1.0, tumbleY);

      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.width * 0.45, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.width,
              height: p.height,
            ),
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
