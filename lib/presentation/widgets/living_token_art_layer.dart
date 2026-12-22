import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/models/token_group.dart';

/// Visual particle atmosphere matched to an MTG token's creature type or color.
enum TokenParticleTheme {
  waterBubbles,
  fireEmbers,
  goldenMotes,
  forestSpores,
  necroticMist,
  aetherShards,
}

/// Resolves the most thematic particle effect for [group] using its creature
/// type first and falling back to its color identity.
TokenParticleTheme resolveParticleTheme(TokenGroup group) {
  final lower = group.name.toLowerCase();

  if (lower.contains('merfolk') ||
      lower.contains('kraken') ||
      lower.contains('leviathan') ||
      lower.contains('octopus') ||
      lower.contains('serpent') ||
      lower.contains('fish') ||
      lower.contains('crab') ||
      lower.contains('shark') ||
      lower.contains('drake') ||
      lower.contains('whale')) {
    return TokenParticleTheme.waterBubbles;
  }

  if (lower.contains('goblin') ||
      lower.contains('dragon') ||
      lower.contains('devil') ||
      lower.contains('elemental') ||
      lower.contains('phoenix') ||
      lower.contains('kobold') ||
      lower.contains('hellion')) {
    return TokenParticleTheme.fireEmbers;
  }

  if (lower.contains('angel') ||
      lower.contains('spirit') ||
      lower.contains('soldier') ||
      lower.contains('knight') ||
      lower.contains('treasure') ||
      lower.contains('gold') ||
      lower.contains('pegasus') ||
      lower.contains('griffin') ||
      lower.contains('cat')) {
    return TokenParticleTheme.goldenMotes;
  }

  if (lower.contains('saproling') ||
      lower.contains('elf') ||
      lower.contains('treefolk') ||
      lower.contains('squirrel') ||
      lower.contains('plant') ||
      lower.contains('beast') ||
      lower.contains('wolf') ||
      lower.contains('insect') ||
      lower.contains('snake') ||
      lower.contains('spider') ||
      lower.contains('ooze') ||
      lower.contains('bear')) {
    return TokenParticleTheme.forestSpores;
  }

  if (lower.contains('zombie') ||
      lower.contains('vampire') ||
      lower.contains('demon') ||
      lower.contains('skeleton') ||
      lower.contains('horror') ||
      lower.contains('phyrexian') ||
      lower.contains('rat') ||
      lower.contains('bat') ||
      lower.contains('wraith') ||
      lower.contains('shade')) {
    return TokenParticleTheme.necroticMist;
  }

  for (final color in group.colors) {
    switch (color) {
      case MtgColor.blue:
        return TokenParticleTheme.waterBubbles;
      case MtgColor.red:
        return TokenParticleTheme.fireEmbers;
      case MtgColor.white:
        return TokenParticleTheme.goldenMotes;
      case MtgColor.green:
        return TokenParticleTheme.forestSpores;
      case MtgColor.black:
        return TokenParticleTheme.necroticMist;
      case MtgColor.colorless:
        continue;
    }
  }

  return TokenParticleTheme.aetherShards;
}

bool _isRunningUnderTestBinding() {
  return WidgetsBinding.instance.runtimeType.toString().contains('Test');
}

/// Applies subtle Ken Burns breathing scale (`1.00 -> 1.06`) and drift (`±5px`)
/// to Scryfall token artwork so tokens feel alive at the tabletop.
class LivingTokenArtMotion extends StatefulWidget {
  const LivingTokenArtMotion({
    super.key,
    required this.enabled,
    required this.child,
    this.animateInTests = false,
  });

  final bool enabled;
  final Widget child;
  final bool animateInTests;

  @override
  State<LivingTokenArtMotion> createState() => _LivingTokenArtMotionState();
}

class _LivingTokenArtMotionState extends State<LivingTokenArtMotion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curved;

  bool get _shouldAnimate =>
      widget.enabled && (widget.animateInTests || !_isRunningUnderTestBinding());

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 9000),
    );
    _curved = CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine);
    if (_shouldAnimate) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant LivingTokenArtMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_shouldAnimate && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!_shouldAnimate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return widget.child;
    }

    return AnimatedBuilder(
      animation: _curved,
      child: widget.child,
      builder: (context, child) {
        final t = _curved.value;
        final scale = 1.0 + (0.06 * t);
        final dx = math.sin(t * math.pi) * 4.5 - 2.25;
        final dy = math.cos(t * math.pi) * 3.0;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..translateByDouble(dx, dy, 0.0, 1.0)
            ..scaleByDouble(scale, scale, 1.0, 1.0),
          child: child,
        );
      },
    );
  }
}

/// Renders lightweight elemental/mana particles matched to a token's creature
/// type or color identity without washing out artwork or text contrast.
class TokenParticleOverlay extends StatefulWidget {
  const TokenParticleOverlay({
    super.key,
    required this.group,
    required this.isTapped,
    this.animateInTests = false,
  });

  final TokenGroup group;
  final bool isTapped;
  final bool animateInTests;

  @override
  State<TokenParticleOverlay> createState() => _TokenParticleOverlayState();
}

class _TokenParticleOverlayState extends State<TokenParticleOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool get _shouldAnimate =>
      !widget.isTapped &&
      (widget.animateInTests || !_isRunningUnderTestBinding());

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6500),
    );
    if (_shouldAnimate) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant TokenParticleOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_shouldAnimate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!_shouldAnimate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = resolveParticleTheme(widget.group);

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            painter: _TokenParticlePainter(
              progress: _controller.value,
              theme: theme,
              seed: widget.group.name.hashCode,
            ),
            size: Size.infinite,
          );
        },
      ),
    );
  }
}

class _TokenParticlePainter extends CustomPainter {
  _TokenParticlePainter({
    required this.progress,
    required this.theme,
    required this.seed,
  });

  final double progress;
  final TokenParticleTheme theme;
  final int seed;

  static const int _particleCount = 12;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final color = switch (theme) {
      TokenParticleTheme.waterBubbles => const Color(0xFF7DD3FC),
      TokenParticleTheme.fireEmbers => const Color(0xFFFB923C),
      TokenParticleTheme.goldenMotes => const Color(0xFFFDE68A),
      TokenParticleTheme.forestSpores => const Color(0xFF86EFAC),
      TokenParticleTheme.necroticMist => const Color(0xFFC084FC),
      TokenParticleTheme.aetherShards => const Color(0xFF67E8F9),
    };

    for (var i = 0; i < _particleCount; i++) {
      final baseX = ((i * 73 + seed.abs()) % 100) / 100.0;
      final phase = ((i * 37 + 19) % 100) / 100.0;
      final speed = 0.8 + ((i % 3) * 0.25);
      final t = (progress * speed + phase) % 1.0;

      final xNorm = (baseX + math.sin(t * math.pi * 2 + i) * 0.04).clamp(
        0.04,
        0.96,
      );
      // Rise upward for bubbles/embers/motes/spores; gentle drift for mist/shards:
      final yNorm = switch (theme) {
        TokenParticleTheme.necroticMist =>
          0.15 + 0.70 * (0.5 + 0.5 * math.sin(t * math.pi * 2 + i)),
        _ => 1.05 - (t * 1.10),
      };

      final fade = math.sin(t * math.pi).clamp(0.0, 1.0);
      final alpha = (0.16 + (i % 3) * 0.07) * fade;
      final radius = switch (theme) {
        TokenParticleTheme.necroticMist => 6.0 + (i % 4) * 2.5,
        TokenParticleTheme.waterBubbles => 2.2 + (i % 3) * 1.2,
        _ => 1.8 + (i % 3) * 0.9,
      };

      final pos = Offset(xNorm * size.width, yNorm * size.height);
      final paint = Paint()
        ..color = color.withValues(alpha: alpha)
        ..blendMode = theme == TokenParticleTheme.necroticMist
            ? BlendMode.softLight
            : BlendMode.srcOver;

      if (theme == TokenParticleTheme.waterBubbles) {
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1;
        canvas.drawCircle(pos, radius, paint);
      } else if (theme == TokenParticleTheme.aetherShards) {
        final path = Path()
          ..moveTo(pos.dx, pos.dy - radius * 1.4)
          ..lineTo(pos.dx + radius, pos.dy)
          ..lineTo(pos.dx, pos.dy + radius * 1.4)
          ..lineTo(pos.dx - radius, pos.dy)
          ..close();
        canvas.drawPath(path, paint);
      } else {
        canvas.drawCircle(pos, radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TokenParticlePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.theme != theme ||
        oldDelegate.seed != seed;
  }
}
