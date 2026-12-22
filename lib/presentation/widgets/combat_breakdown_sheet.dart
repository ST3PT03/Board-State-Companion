import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/board_notifier.dart';
import '../../application/token_enhancers_notifier.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/token_group.dart';

/// Pure combat damage summary across all creature stacks on the battlefield.
class CombatDamageSummary {
  const CombatDamageSummary({
    required this.totalPower,
    required this.attackingPower,
    required this.readyPower,
    required this.keywordPower,
    required this.stacks,
  });

  final int totalPower;
  final int attackingPower;
  final int readyPower;
  final Map<String, int> keywordPower;
  final List<({TokenGroup group, int unitPower, int unitToughness, int stackPower})> stacks;
}

const List<String> kTrackedCombatKeywords = [
  'Flying',
  'Trample',
  'Lifelink',
  'First Strike',
  'Double Strike',
  'Menace',
  'Deathtouch',
];

CombatDamageSummary computeCombatDamageSummary(
  List<TokenGroup> groups,
  TokenEnhancersState enhancers,
) {
  var totalPower = 0;
  var attackingPower = 0;
  var readyPower = 0;
  final keywordPower = <String, int>{};
  final stacks =
      <({TokenGroup group, int unitPower, int unitToughness, int stackPower})>[];

  for (final g in groups) {
    if (!g.isCreature) continue;
    final pt = enhancers.effectivePtFor(g, groups);
    final unitPower = pt.power < 0 ? 0 : pt.power;
    final hasDoubleStrike =
        g.keywords.any((k) => k.toLowerCase() == 'double strike');
    final strikeMult = hasDoubleStrike ? 2 : 1;
    final stackPower = unitPower * g.count * strikeMult;

    totalPower += stackPower;
    if (g.isTapped) {
      attackingPower += stackPower;
    } else {
      readyPower += stackPower;
    }

    for (final tracked in kTrackedCombatKeywords) {
      final hasKw = g.keywords.any(
        (k) => k.trim().toLowerCase() == tracked.toLowerCase(),
      );
      if (hasKw && stackPower > 0) {
        keywordPower[tracked] = (keywordPower[tracked] ?? 0) + stackPower;
      }
    }

    stacks.add((
      group: g,
      unitPower: unitPower,
      unitToughness: pt.toughness,
      stackPower: stackPower,
    ));
  }

  return CombatDamageSummary(
    totalPower: totalPower,
    attackingPower: attackingPower,
    readyPower: readyPower,
    keywordPower: keywordPower,
    stacks: stacks,
  );
}

/// Bottom sheet showing total, attacking (tapped), and per-keyword evasion
/// combat damage (Flying, Trample, Lifelink, Double Strike, Menace, etc.).
class CombatBreakdownSheet extends ConsumerWidget {
  const CombatBreakdownSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 620),
      backgroundColor: Colors.transparent,
      builder: (_) => const CombatBreakdownSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(boardNotifierProvider);
    final enhancers = ref.watch(tokenEnhancersProvider);
    final summary = computeCombatDamageSummary(board.tokenGroups, enhancers);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF16191D) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: AppTheme.accentGold.withValues(alpha: 0.4),
          width: 1.4,
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            18,
            12,
            18,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: onSurface.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppTheme.accentGold.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.flash_on_rounded,
                      color: AppTheme.accentGold,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Combat Damage Breakdown',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: onSurface,
                          ),
                        ),
                        Text(
                          'Includes +1/+1 counters, Double Strike, & active P/T multipliers.',
                          style: TextStyle(
                            fontSize: 12,
                            color: onSurface.withValues(alpha: 0.65),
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
              Row(
                children: [
                  Expanded(
                    child: _CombatMetricCard(
                      label: 'TOTAL POWER',
                      value: '${summary.totalPower}',
                      color: AppTheme.accentGold,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _CombatMetricCard(
                      label: 'ATTACKING (TAPPED)',
                      value: '${summary.attackingPower}',
                      color: AppTheme.dangerCrimson,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _CombatMetricCard(
                      label: 'READY',
                      value: '${summary.readyPower}',
                      color: AppTheme.buffEmerald,
                    ),
                  ),
                ],
              ),
              if (summary.keywordPower.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'BY KEYWORD / EVASION',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                    color: onSurface.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final entry in summary.keywordPower.entries)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.lotusCyan.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppTheme.lotusCyan.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          '${entry.key}: ${entry.value} dmg',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: onSurface,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Text(
                'CREATURE STACKS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                  color: onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 8),
              if (summary.stacks.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'No creature tokens on the battlefield.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: onSurface.withValues(alpha: 0.6)),
                  ),
                )
              else
                for (final row in summary.stacks) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: row.group.isTapped
                          ? AppTheme.dangerCrimson.withValues(alpha: 0.08)
                          : onSurface.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: row.group.isTapped
                            ? AppTheme.dangerCrimson.withValues(alpha: 0.35)
                            : onSurface.withValues(alpha: 0.10),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${row.group.count}× ${row.group.name} (${row.unitPower}/${row.unitToughness})',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: onSurface,
                                ),
                              ),
                              if (row.group.keywords.isNotEmpty ||
                                  row.group.isTapped)
                                Text(
                                  [
                                    if (row.group.isTapped) 'Tapped/Attacking',
                                    ...row.group.keywords,
                                  ].join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: onSurface.withValues(alpha: 0.65),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${row.stackPower} dmg',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: AppTheme.accentGold,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CombatMetricCard extends StatelessWidget {
  const _CombatMetricCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.72),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
