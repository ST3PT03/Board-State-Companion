import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/board_notifier.dart';
import '../../application/board_reducer.dart' show canonicalizeTokenNoun;
import '../../application/token_enhancers_notifier.dart';
import '../../core/theme/app_theme.dart';

/// Bottom sheet allowing players to toggle active MTG token doubler cards
/// (Parallel Lives, Doubling Season, Anointed Procession, Mondrak, etc.) and
/// Power/Toughness multipliers (Banner of Kinship, Shared Animosity, etc.).
class TokenEnhancerSheet extends ConsumerWidget {
  const TokenEnhancerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 620),
      backgroundColor: Colors.transparent,
      builder: (_) => const TokenEnhancerSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enhancers = ref.watch(tokenEnhancersProvider);
    final notifier = ref.read(tokenEnhancersProvider.notifier);
    final boardGroups = ref.watch(boardNotifierProvider).tokenGroups;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final multiplier = enhancers.effectiveMultiplier;
    final isDoublerActive = multiplier > 1;
    final hasAnyActive = enhancers.hasAnyActiveEnhancer;

    // Distinct creature types on the battlefield for Banner of Kinship type selection.
    final creatureTypeNames = <String>[];
    final seenTypes = <String>{};
    for (final g in boardGroups) {
      if (!g.isCreature) continue;
      final key = canonicalizeTokenNoun(g.name);
      if (seenTypes.add(key)) {
        creatureTypeNames.add(g.name);
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF16191D) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: hasAnyActive
              ? AppTheme.accentGold.withValues(alpha: 0.6)
              : Colors.white12,
          width: 1.5,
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
              // Grab handle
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

              // Title Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: hasAnyActive
                          ? AppTheme.accentGold.withValues(alpha: 0.18)
                          : onSurface.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.bolt_rounded,
                      color: hasAnyActive ? AppTheme.accentGold : onSurface,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Token Enhancers & Doublers',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: onSurface,
                          ),
                        ),
                        Text(
                          'Simulates token doublers & P/T multipliers on the battlefield.',
                          style: TextStyle(
                            fontSize: 12,
                            color: onSurface.withValues(alpha: 0.65),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (hasAnyActive)
                    OutlinedButton.icon(
                      key: const ValueKey('reset-enhancers-button'),
                      onPressed: () =>
                          ref.read(tokenEnhancersProvider.notifier).reset(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.accentGold,
                        backgroundColor:
                            AppTheme.accentGold.withValues(alpha: 0.12),
                        side: BorderSide(
                          color: AppTheme.accentGold.withValues(alpha: 0.55),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        visualDensity: VisualDensity.compact,
                        minimumSize: const Size(0, 36),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      icon: const Icon(Icons.restart_alt_rounded, size: 15),
                      label: const Text(
                        'Reset (1x)',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),

              // Active Multiplier Banner Card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: hasAnyActive
                        ? [
                            AppTheme.accentGold.withValues(alpha: 0.22),
                            const Color(0xFF1E242B),
                          ]
                        : [
                            onSurface.withValues(alpha: 0.06),
                            onSurface.withValues(alpha: 0.03),
                          ],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: hasAnyActive
                        ? AppTheme.accentGold
                        : onSurface.withValues(alpha: 0.12),
                    width: 1.4,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: hasAnyActive
                            ? AppTheme.accentGold
                            : onSurface.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        isDoublerActive
                            ? '${multiplier}x'
                            : (enhancers.hasActivePtModifiers ? 'P/T' : '1x'),
                        style: TextStyle(
                          color: hasAnyActive ? Colors.black : onSurface,
                          fontSize: isDoublerActive ? 22 : 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isDoublerActive
                                ? 'Active Multiplier: ${enhancers.summaryLabel}'
                                : (enhancers.hasActivePtModifiers
                                    ? 'Active P/T Buff: ${enhancers.ptSummaryLabel}'
                                    : 'Standard 1x (No doubler on board)'),
                            style: TextStyle(
                              color: hasAnyActive
                                  ? AppTheme.accentGold
                                  : onSurface,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          if (isDoublerActive) ...[
                            const SizedBox(height: 3),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: AppTheme.accentGold
                                      .withValues(alpha: 0.3),
                                  width: 0.8,
                                ),
                              ),
                              child: Text(
                                enhancers.calculationFormula,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.accentGold,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 2),
                          Text(
                            isDoublerActive
                                ? 'Creating 1 token will automatically create $multiplier instead! ${enhancers.doublesCounters ? '(+1/+1 counters also doubled)' : ''}'
                                : (enhancers.hasActivePtModifiers
                                    ? 'Creature token P/T shields reflect active buffs.'
                                    : 'Spawns normal token quantities.'),
                            style: TextStyle(
                              color: onSurface.withValues(alpha: 0.7),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Iconic MTG Token Doublers Checklist
              Text(
                'ACTIVE CARDS ON BATTLEFIELD',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                  color: onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 8),
              for (final card in kKnownEnhancerCards) ...[
                _EnhancerCardTile(
                  card: card,
                  isSelected: enhancers.activeCardIds.contains(card.id),
                  onToggle: () => notifier.toggleCard(card.id),
                ),
                const SizedBox(height: 6),
              ],

              const SizedBox(height: 14),

              // Power / Toughness Multipliers Section
              Row(
                children: [
                  Icon(
                    Icons.shield_rounded,
                    size: 14,
                    color: AppTheme.buffEmerald,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'POWER / TOUGHNESS MULTIPLIERS',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                        color: onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final card in kKnownPtMultiplierCards) ...[
                _PtMultiplierCardTile(
                  card: card,
                  isSelected: enhancers.activePtCardIds.contains(card.id),
                  onToggle: () => notifier.togglePtCard(
                    card.id,
                    currentGroups: boardGroups,
                  ),
                  bannerControls: card.id == 'banner_of_kinship' &&
                          enhancers.activePtCardIds.contains(card.id)
                      ? _BannerOfKinshipControls(
                          chosenType: enhancers.bannerChosenType,
                          fellowshipCounters:
                              enhancers.bannerFellowshipCounters,
                          creatureTypeNames: creatureTypeNames,
                          onSelectType: (type) => notifier.setBannerChosenType(
                            type,
                            currentGroups: boardGroups,
                          ),
                          onChangedCounters:
                              notifier.setBannerFellowshipCounters,
                        )
                      : card.id == 'shared_animosity' &&
                              enhancers.activePtCardIds.contains(card.id)
                          ? _SharedAnimosityControls(
                              attackingOnly:
                                  enhancers.sharedAnimosityAttackingOnly,
                              onChanged:
                                  notifier.setSharedAnimosityAttackingOnly,
                            )
                          : null,
                ),
                const SizedBox(height: 6),
              ],

              const SizedBox(height: 8),
              _CustomAnthemCard(
                powerBonus: enhancers.customPowerBonus,
                toughnessBonus: enhancers.customToughnessBonus,
                anthemType: enhancers.customAnthemType,
                creatureTypeNames: creatureTypeNames,
                onChangedBonus: (p, t) =>
                    notifier.setCustomAnthemBonus(power: p, toughness: t),
                onSelectType: notifier.setCustomAnthemType,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EnhancerCardTile extends StatelessWidget {
  const _EnhancerCardTile({
    required this.card,
    required this.isSelected,
    required this.onToggle,
  });

  final MtgEnhancerCard card;
  final bool isSelected;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? AppTheme.accentGold.withValues(alpha: 0.12)
                : onSurface.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? AppTheme.accentGold
                  : onSurface.withValues(alpha: 0.12),
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Checkbox(
                value: isSelected,
                activeColor: AppTheme.accentGold,
                checkColor: Colors.black,
                onChanged: (_) => onToggle(),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            card.name,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color:
                                  isSelected ? AppTheme.accentGold : onSurface,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: onSurface.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            card.manaCost,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: onSurface.withValues(alpha: 0.8),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      card.description,
                      style: TextStyle(
                        fontSize: 11,
                        color: onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppTheme.accentGold
                      : onSurface.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${card.multiplier}x',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: isSelected ? Colors.black : onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PtMultiplierCardTile extends StatelessWidget {
  const _PtMultiplierCardTile({
    required this.card,
    required this.isSelected,
    required this.onToggle,
    this.bannerControls,
  });

  final MtgPtMultiplierCard card;
  final bool isSelected;
  final VoidCallback onToggle;
  final Widget? bannerControls;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? AppTheme.buffEmerald.withValues(alpha: 0.12)
                : onSurface.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? AppTheme.buffEmerald
                  : onSurface.withValues(alpha: 0.12),
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Checkbox(
                    value: isSelected,
                    activeColor: AppTheme.buffEmerald,
                    checkColor: Colors.black,
                    onChanged: (_) => onToggle(),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                card.name,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: isSelected
                                      ? AppTheme.buffEmerald
                                      : onSurface,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: onSurface.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                card.manaCost,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: onSurface.withValues(alpha: 0.8),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          card.description,
                          style: TextStyle(
                            fontSize: 11,
                            color: onSurface.withValues(alpha: 0.65),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppTheme.buffEmerald
                          : onSurface.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      card.badgeLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: isSelected ? Colors.black : onSurface,
                      ),
                    ),
                  ),
                ],
              ),
              if (bannerControls != null) ...[
                const SizedBox(height: 10),
                bannerControls!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BannerOfKinshipControls extends StatelessWidget {
  const _BannerOfKinshipControls({
    required this.chosenType,
    required this.fellowshipCounters,
    required this.creatureTypeNames,
    required this.onSelectType,
    required this.onChangedCounters,
  });

  final String? chosenType;
  final int fellowshipCounters;
  final List<String> creatureTypeNames;
  final void Function(String? type) onSelectType;
  final void Function(int count) onChangedCounters;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppTheme.buffEmerald.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Fellowship Counters:',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: onSurface.withValues(alpha: 0.85),
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('banner-counters-minus'),
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: const Icon(Icons.remove_circle_outline_rounded, size: 18),
                onPressed: fellowshipCounters > 0
                    ? () => onChangedCounters(fellowshipCounters - 1)
                    : null,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '+$fellowshipCounters/+$fellowshipCounters',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.buffEmerald,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('banner-counters-plus'),
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                onPressed: () => onChangedCounters(fellowshipCounters + 1),
              ),
            ],
          ),
          if (creatureTypeNames.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Chosen Type:',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: onSurface.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: chosenType == null || chosenType!.isEmpty,
                  onSelected: (_) => onSelectType(null),
                  visualDensity: VisualDensity.compact,
                ),
                for (final typeName in creatureTypeNames)
                  ChoiceChip(
                    label: Text(typeName),
                    selected: chosenType != null &&
                        canonicalizeTokenNoun(chosenType!) ==
                            canonicalizeTokenNoun(typeName),
                    onSelected: (_) => onSelectType(typeName),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SharedAnimosityControls extends StatelessWidget {
  const _SharedAnimosityControls({
    required this.attackingOnly,
    required this.onChanged,
  });

  final bool attackingOnly;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppTheme.buffEmerald.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Tapped (attacking) creatures only',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: onSurface.withValues(alpha: 0.85),
              ),
            ),
          ),
          Switch.adaptive(
            key: const ValueKey('shared-animosity-attacking-only'),
            value: attackingOnly,
            activeTrackColor: AppTheme.buffEmerald,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _CustomAnthemCard extends StatelessWidget {
  const _CustomAnthemCard({
    required this.powerBonus,
    required this.toughnessBonus,
    required this.anthemType,
    required this.creatureTypeNames,
    required this.onChangedBonus,
    required this.onSelectType,
  });

  final int powerBonus;
  final int toughnessBonus;
  final String? anthemType;
  final List<String> creatureTypeNames;
  final void Function(int power, int toughness) onChangedBonus;
  final void Function(String? type) onSelectType;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final isActive = powerBonus != 0 || toughnessBonus != 0;
    final pLabel = powerBonus >= 0 ? '+$powerBonus' : '$powerBonus';
    final tLabel = toughnessBonus >= 0 ? '+$toughnessBonus' : '$toughnessBonus';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isActive
            ? AppTheme.buffEmerald.withValues(alpha: 0.12)
            : onSurface.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isActive
              ? AppTheme.buffEmerald
              : onSurface.withValues(alpha: 0.12),
          width: isActive ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Custom Lord / Anthem',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: isActive ? AppTheme.buffEmerald : onSurface,
                      ),
                    ),
                    Text(
                      'Static P/T buff (e.g. Merfolk Lords, Glorious Anthem).',
                      style: TextStyle(
                        fontSize: 11,
                        color: onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isActive
                      ? AppTheme.buffEmerald
                      : onSurface.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$pLabel/$tLabel',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    color: isActive ? Colors.black : onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Power:',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: onSurface.withValues(alpha: 0.8),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('custom-anthem-power-minus'),
                    visualDensity: VisualDensity.compact,
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 40),
                    icon: const Icon(Icons.remove_circle_outline_rounded,
                        size: 20),
                    onPressed: () =>
                        onChangedBonus(powerBonus - 1, toughnessBonus),
                  ),
                  Text(
                    pLabel,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('custom-anthem-power-plus'),
                    visualDensity: VisualDensity.compact,
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 40),
                    icon:
                        const Icon(Icons.add_circle_outline_rounded, size: 20),
                    onPressed: () =>
                        onChangedBonus(powerBonus + 1, toughnessBonus),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Toughness:',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: onSurface.withValues(alpha: 0.8),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('custom-anthem-toughness-minus'),
                    visualDensity: VisualDensity.compact,
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 40),
                    icon: const Icon(Icons.remove_circle_outline_rounded,
                        size: 20),
                    onPressed: () =>
                        onChangedBonus(powerBonus, toughnessBonus - 1),
                  ),
                  Text(
                    tLabel,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('custom-anthem-toughness-plus'),
                    visualDensity: VisualDensity.compact,
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 40),
                    icon:
                        const Icon(Icons.add_circle_outline_rounded, size: 20),
                    onPressed: () =>
                        onChangedBonus(powerBonus, toughnessBonus + 1),
                  ),
                ],
              ),
            ],
          ),
          if (creatureTypeNames.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: anthemType == null || anthemType!.isEmpty,
                  onSelected: (_) => onSelectType(null),
                  visualDensity: VisualDensity.compact,
                ),
                for (final typeName in creatureTypeNames)
                  ChoiceChip(
                    label: Text(typeName),
                    selected: anthemType != null &&
                        canonicalizeTokenNoun(anthemType!) ==
                            canonicalizeTokenNoun(typeName),
                    onSelected: (_) => onSelectType(typeName),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
