import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'board_screen.dart';

/// Animated startup screen showcasing the Board State Companion emblem and
/// Lotus-inspired vibrant mana aura.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    this.duration = const Duration(milliseconds: 1800),
  });

  /// Total duration the splash screen remains visible before transitioning.
  final Duration duration;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;
  Timer? _navigationTimer;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );

    _scaleAnimation = Tween<double>(begin: 0.90, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );

    _controller.forward();

    // Automatically navigate to the battlefield once animation finishes
    _navigationTimer = Timer(widget.duration, () {
      if (mounted) {
        _proceedToBattlefield();
      }
    });
  }

  void _proceedToBattlefield() {
    if (_navigated) return;
    _navigated = true;
    _navigationTimer?.cancel();
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const BoardScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF06080E) : const Color(0xFFF4F6FB);
    final primaryAccent = theme.colorScheme.primary;

    return Scaffold(
      backgroundColor: bgColor,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _proceedToBattlefield,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Ambient Lotus-style radial mana glow centered symmetrically
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.center,
                  radius: 0.95,
                  colors: [
                    primaryAccent.withValues(alpha: isDark ? 0.22 : 0.14),
                    AppTheme.lotusCyan.withValues(alpha: isDark ? 0.08 : 0.05),
                    bgColor,
                  ],
                  stops: const [0.0, 0.48, 1.0],
                ),
              ),
            ),

            Center(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: ScaleTransition(
                  scale: _scaleAnimation,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 20,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Concentric blue/mana aura locked directly behind the emblem center
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: 300,
                              height: 300,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  center: Alignment.center,
                                  colors: [
                                    AppTheme.lotusCyan.withValues(
                                      alpha: isDark ? 0.26 : 0.16,
                                    ),
                                    primaryAccent.withValues(
                                      alpha: isDark ? 0.14 : 0.09,
                                    ),
                                    Colors.transparent,
                                  ],
                                  stops: const [0.0, 0.55, 1.0],
                                ),
                              ),
                            ),
                            Container(
                              width: 210,
                              height: 210,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.45),
                                    blurRadius: 32,
                                    offset: const Offset(0, 12),
                                  ),
                                  BoxShadow(
                                    color: primaryAccent.withValues(alpha: 0.30),
                                    blurRadius: 44,
                                    spreadRadius: 4,
                                  ),
                                  BoxShadow(
                                    color: AppTheme.accentGold
                                        .withValues(alpha: 0.18),
                                    blurRadius: 24,
                                    spreadRadius: 1,
                                  ),
                                ],
                                border: Border.all(
                                  color: primaryAccent.withValues(alpha: 0.55),
                                  width: 2.0,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Image.asset(
                                'assets/images/bsb_emblem.png',
                                fit: BoxFit.cover,
                                alignment: Alignment.center,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: const Color(0xFF151A24),
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      Icons.auto_awesome_rounded,
                                      size: 72,
                                      color: AppTheme.accentGold,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),

                        // Primary App Title: BOARD STATE COMPANION
                        Text(
                          'BOARD STATE COMPANION',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.8,
                            height: 1.15,
                            color:
                                isDark ? Colors.white : const Color(0xFF0F172A),
                            shadows: isDark
                                ? [
                                    Shadow(
                                      color:
                                          primaryAccent.withValues(alpha: 0.5),
                                      blurRadius: 18,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Vibrant Subtitle / Tabletop Tracker Pill
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                primaryAccent.withValues(
                                  alpha: isDark ? 0.22 : 0.14,
                                ),
                                AppTheme.accentGold.withValues(
                                  alpha: isDark ? 0.16 : 0.12,
                                ),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: primaryAccent.withValues(
                                alpha: isDark ? 0.45 : 0.35,
                              ),
                            ),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.auto_awesome,
                                  size: 14,
                                  color: isDark
                                      ? AppTheme.accentGold
                                      : const Color(0xFFB45309),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'MTG TOKEN & TABLETOP TRACKER',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.5,
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.92)
                                        : const Color(0xFF0F172A),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

