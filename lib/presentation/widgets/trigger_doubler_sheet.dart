import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/stack_manager_notifier.dart';
import '../../core/theme/app_theme.dart';

/// Bottom sheet displaying a full checklist of MTG Trigger Doublers & Stack Copiers
/// (Ulalek, Echoes of Eternity, Roaming Throne, Panharmonicon, Isshin, Yarok, etc.),
/// modeled directly on the Token Doublers checklist.
class TriggerDoublerSheet extends ConsumerWidget {
  const TriggerDoublerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 640),
      backgroundColor: Colors.transparent,
      builder: (_) => const TriggerDoublerSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stackState = ref.watch(stackManagerProvider);
    final notifier = ref.read(stackManagerProvider.notifier);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final trigMult = stackState.effectiveTriggerMultiplier;
    final isActive = trigMult > 1 ||
        stackState.isUlalekActive ||
        stackState.autoSpellCopiesCount > 0;

    return Container(
      margin: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 24,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF101522) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: isActive
              ? AppTheme.lotusPink.withValues(alpha: 0.75)
              : onSurface.withValues(alpha: 0.16),
          width: 1.6,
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
                      color: isActive
                          ? AppTheme.lotusPink.withValues(alpha: 0.18)
                          : onSurface.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.all_inclusive_rounded,
                      color: isActive ? AppTheme.lotusPink : onSurface,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Trigger Doublers & Stack Copiers',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: onSurface,
                          ),
                        ),
                        Text(
                          'Check off active battlefield engines (Ulalek, Echoes, Roaming Throne, Panharmonicon).',
                          style: TextStyle(
                            fontSize: 12,
                            color: onSurface.withValues(alpha: 0.68),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isActive)
                    TextButton(
                      onPressed: notifier.resetDoublers,
                      child: const Text('Reset (1x)'),
                    ),
                ],
              ),
              const SizedBox(height: 14),

              // Active Trigger Multiplier Banner Card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isActive
                        ? [
                            AppTheme.lotusPink.withValues(alpha: 0.24),
                            AppTheme.lotusCyan.withValues(alpha: 0.14),
                          ]
                        : [
                            onSurface.withValues(alpha: 0.06),
                            onSurface.withValues(alpha: 0.03),
                          ],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isActive
                        ? AppTheme.lotusPink
                        : onSurface.withValues(alpha: 0.14),
                    width: 1.5,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: isActive
                            ? const LinearGradient(
                                colors: [AppTheme.lotusPink, Color(0xFF7928CA)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              )
                            : null,
                        color: isActive
                            ? null
                            : onSurface.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Text(
                        '${trigMult}x',
                        style: TextStyle(
                          color: isActive ? Colors.white : onSurface,
                          fontSize: 22,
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
                            stackState.triggerMultiplierFormula,
                            style: TextStyle(
                              color: isActive ? AppTheme.lotusPink : onSurface,
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            isActive
                                ? 'Every triggered ability added to the stack automatically triggers $trigMult times! ${stackState.isUlalekActive ? 'Casting spells also adds Ulalek {C}{C} triggers!' : ''}'
                                : 'Triggers resolve 1x as normal.',
                            style: TextStyle(
                              color: onSurface.withValues(alpha: 0.75),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Quick Preset Trigger Multiplier Chips
              Text(
                'QUICK TRIGGER MULTIPLIER OVERRIDE',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                  color: onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final mult in [1, 2, 3, 4, 5, 6, 8, 12, 16])
                    ChoiceChip(
                      label: Text('${mult}x'),
                      selected: trigMult == mult &&
                          stackState.useCustomTriggerMultiplier,
                      visualDensity: VisualDensity.compact,
                      selectedColor: AppTheme.lotusPink,
                      labelStyle: TextStyle(
                        color: (trigMult == mult &&
                                stackState.useCustomTriggerMultiplier)
                            ? Colors.white
                            : onSurface,
                        fontWeight: FontWeight.w800,
                      ),
                      onSelected: (_) =>
                          notifier.setCustomTriggerMultiplier(mult),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // Categorized Checklist of Iconic Trigger Doublers & Stack Copiers
              for (final category in TriggerDoublerCategory.values) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 8),
                  child: Text(
                    category.title.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.9,
                      color: AppTheme.lotusCyan,
                    ),
                  ),
                ),
                for (final card in kKnownTriggerDoublerCards
                    .where((c) => c.category == category)) ...[
                  () {
                    final count = stackState.getDoublerCount(card.id);
                    return _TriggerDoublerCardTile(
                      key: ValueKey('trigger-doubler-${card.id}'),
                      card: card,
                      count: count,
                      isSelected: count > 0,
                      onToggle: () => notifier.toggleTriggerDoubler(card.id),
                      onIncrement: () =>
                          notifier.incrementDoublerCount(card.id),
                      onDecrement: () =>
                          notifier.decrementDoublerCount(card.id),
                    );
                  }(),
                  const SizedBox(height: 6),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TriggerDoublerCardTile extends StatelessWidget {
  const _TriggerDoublerCardTile({
    super.key,
    required this.card,
    required this.count,
    required this.isSelected,
    required this.onToggle,
    required this.onIncrement,
    required this.onDecrement,
  });

  final MtgTriggerDoublerCard card;
  final int count;
  final bool isSelected;
  final VoidCallback onToggle;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final accent = card.spawnsUlalekTrigger
        ? AppTheme.lotusPink
        : (card.copiesSpells > 0 ? AppTheme.lotusCyan : AppTheme.accentGold);

    final totalTriggers = card.extraTriggers * (count > 0 ? count : 1);
    final totalSpellCopies = card.copiesSpells * (count > 0 ? count : 1);

    final badgeText = card.spawnsUlalekTrigger
        ? (count > 1 ? 'COPY STACK (×$count)' : 'COPY STACK')
        : (totalSpellCopies > 0 && totalTriggers > 0)
            ? '+$totalTriggers TRIG & +$totalSpellCopies SPELL'
            : (totalSpellCopies > 0)
                ? '+$totalSpellCopies SPELL'
                : '+$totalTriggers TRIG';

    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? accent.withValues(alpha: 0.14)
              : onSurface.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? accent : onSurface.withValues(alpha: 0.12),
            width: isSelected ? 1.6 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Checkbox(
              value: isSelected,
              activeColor: accent,
              checkColor: accent.computeLuminance() > 0.45
                  ? Colors.black
                  : Colors.white,
              onChanged: (_) => onToggle(),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: InkWell(
                onTap: onToggle,
                borderRadius: BorderRadius.circular(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 2,
                      children: [
                        Text(
                          card.name,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: isSelected ? accent : onSurface,
                          ),
                        ),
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
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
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
                        height: 1.28,
                        color: onSurface.withValues(alpha: 0.68),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
            if (isSelected)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 38, minHeight: 38),
                    tooltip: 'Remove 1 from battlefield',
                    onPressed: onDecrement,
                    icon: Icon(
                      Icons.remove_circle_outline_rounded,
                      size: 20,
                      color: accent,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.20),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: accent.withValues(alpha: 0.6)),
                    ),
                    child: Text(
                      '$count ON BOARD',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                        color: accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 38, minHeight: 38),
                    tooltip: 'Add another copy to battlefield',
                    onPressed: onIncrement,
                    icon: Icon(
                      Icons.add_circle_outline_rounded,
                      size: 20,
                      color: accent,
                    ),
                  ),
                ],
              )
            else
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  color: onSurface.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: onSurface,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
