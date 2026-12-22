import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';

/// Quick tabletop Dice, Coin Flip, and Planar Die modal inspired by Lotus.
class DiceRollerSheet extends StatefulWidget {
  const DiceRollerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const DiceRollerSheet(),
    );
  }

  @override
  State<DiceRollerSheet> createState() => _DiceRollerSheetState();
}

class _DiceRollerSheetState extends State<DiceRollerSheet>
    with SingleTickerProviderStateMixin {
  final math.Random _rng = math.Random();
  String _resultTitle = '20';
  String _resultSubtitle = 'Tap any die below to roll';
  Color _accentColor = AppTheme.lotusPink;
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      lowerBound: 0.88,
      upperBound: 1.0,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _triggerRoll({
    required String value,
    required String label,
    required Color color,
  }) {
    HapticFeedback.mediumImpact();
    setState(() {
      _resultTitle = value;
      _resultSubtitle = label;
      _accentColor = color;
    });
    _pulseController.forward(from: 0.88);
  }

  void _rollDie(int sides, Color color) {
    final val = _rng.nextInt(sides) + 1;
    final critNote = (sides == 20 && val == 20)
        ? ' • CRITICAL 20!'
        : (sides == 20 && val == 1)
            ? ' • Natural 1'
            : '';
    _triggerRoll(
      value: '$val',
      label: 'Rolled D$sides$critNote',
      color: color,
    );
  }

  void _rollTwoD6() {
    final d1 = _rng.nextInt(6) + 1;
    final d2 = _rng.nextInt(6) + 1;
    final sum = d1 + d2;
    _triggerRoll(
      value: '$sum',
      label: '2D6 High Roll ($d1 + $d2)',
      color: AppTheme.lotusCyan,
    );
  }

  void _flipCoin() {
    final heads = _rng.nextBool();
    _triggerRoll(
      value: heads ? 'HEADS' : 'TAILS',
      label: heads ? 'Coin Flip — Won Flip!' : 'Coin Flip — Lost Flip',
      color: heads ? AppTheme.buffEmerald : AppTheme.accentGold,
    );
  }

  void _rollPlanarDie() {
    final roll = _rng.nextInt(6) + 1;
    if (roll == 1) {
      _triggerRoll(
        value: 'CHAOS',
        label: 'Planar Die — Trigger Chaos Ability!',
        color: AppTheme.lotusPink,
      );
    } else if (roll == 6) {
      _triggerRoll(
        value: 'WALK',
        label: 'Planar Die — Planeswalk to Next Plane!',
        color: AppTheme.lotusCyan,
      );
    } else {
      _triggerRoll(
        value: 'BLANK',
        label: 'Planar Die — Nothing Happens ($roll/6)',
        color: Colors.blueGrey,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;

    return Container(
      constraints: const BoxConstraints(maxWidth: 540),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF101522) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: _accentColor.withValues(alpha: 0.55),
          width: 1.6,
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: onSurface.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Icon(
                          Icons.casino_rounded,
                          color: _accentColor,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Tabletop Dice & Coin Roller',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Big Animated Result Display
              ScaleTransition(
                scale: _pulseController,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 22,
                    horizontal: 16,
                  ),
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      radius: 1.1,
                      colors: [
                        _accentColor.withValues(alpha: isDark ? 0.26 : 0.16),
                        onSurface.withValues(alpha: 0.04),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _accentColor.withValues(alpha: 0.65),
                      width: 1.8,
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        _resultTitle,
                        key: const ValueKey('dice-result-value'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                          height: 1.05,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _resultSubtitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: _accentColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Dice Buttons Grid
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _DieButton(
                    key: const ValueKey('roll-d20-btn'),
                    label: 'D20',
                    subtitle: 'Spindown',
                    color: AppTheme.lotusPink,
                    onTap: () => _rollDie(20, AppTheme.lotusPink),
                  ),
                  _DieButton(
                    key: const ValueKey('roll-2d6-btn'),
                    label: '2D6',
                    subtitle: 'High Roll',
                    color: AppTheme.lotusCyan,
                    onTap: _rollTwoD6,
                  ),
                  _DieButton(
                    key: const ValueKey('roll-d6-btn'),
                    label: 'D6',
                    subtitle: 'Cube',
                    color: AppTheme.accentGold,
                    onTap: () => _rollDie(6, AppTheme.accentGold),
                  ),
                  _DieButton(
                    key: const ValueKey('roll-coin-btn'),
                    label: 'Coin',
                    subtitle: '50 / 50',
                    color: AppTheme.buffEmerald,
                    onTap: _flipCoin,
                  ),
                  _DieButton(
                    key: const ValueKey('roll-d12-btn'),
                    label: 'D12',
                    subtitle: '1–12',
                    color: AppTheme.lotusViolet,
                    onTap: () => _rollDie(12, AppTheme.lotusViolet),
                  ),
                  _DieButton(
                    key: const ValueKey('roll-planar-btn'),
                    label: 'Planar',
                    subtitle: 'Chaos / Walk',
                    color: Colors.orangeAccent,
                    onTap: _rollPlanarDie,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DieButton extends StatelessWidget {
  const _DieButton({
    super.key,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 98,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: color.withValues(alpha: 0.55),
              width: 1.3,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: onSurface.withValues(alpha: 0.65),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
