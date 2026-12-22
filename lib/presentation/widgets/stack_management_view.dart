import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/stack_manager_notifier.dart';
import '../../core/theme/app_theme.dart';
import 'trigger_doubler_sheet.dart';

/// Full-featured MTG Commander Stack Visualizer & Trigger Doubler View.
///
/// Renders spells and triggered abilities as glowing tabletop cards in
/// **Last-In, First-Out (LIFO)** order (Top of Stack resolves first!), with
/// animated card removal upon resolution, 1-tap Ulalek `{C}{C}` stack copying,
/// and a full Trigger Doublers checklist.
class StackManagementView extends ConsumerStatefulWidget {
  const StackManagementView({super.key});

  @override
  ConsumerState<StackManagementView> createState() =>
      _StackManagementViewState();
}

class _StackManagementViewState extends ConsumerState<StackManagementView> {
  final Set<String> _resolvingIds = {};

  Future<void> _animateAndResolve(
    String itemId,
    VoidCallback resolveAction,
  ) async {
    if (_resolvingIds.contains(itemId)) return;
    HapticFeedback.mediumImpact();
    setState(() => _resolvingIds.add(itemId));
    await Future<void>.delayed(const Duration(milliseconds: 230));
    if (mounted) {
      resolveAction();
      setState(() => _resolvingIds.remove(itemId));
    }
  }

  Future<void> _promptCustomSpellOrTrigger(BuildContext context) async {
    final nameCtrl = TextEditingController(text: 'Eldrazi Spell');
    final triggerCtrl =
        TextEditingController(text: 'When you cast this spell, draw 2 cards');
    var includeCastTrigger = true;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Text(
              'Cast Spell onto Stack',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Spell Name (e.g. Ulamog, Kozilek)',
                  ),
                ),
                const SizedBox(height: 10),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: includeCastTrigger,
                  title: const Text(
                    'Has a Cast / ETB Trigger',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  onChanged: (v) =>
                      setDialogState(() => includeCastTrigger = v ?? false),
                ),
                if (includeCastTrigger)
                  TextField(
                    controller: triggerCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Trigger Effect Text',
                    ),
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  final name = nameCtrl.text.trim().isEmpty
                      ? 'Spell'
                      : nameCtrl.text.trim();
                  ref.read(stackManagerProvider.notifier).castSpellCombo(
                        spellName: name,
                        castTriggerText:
                            includeCastTrigger ? triggerCtrl.text : null,
                      );
                  Navigator.of(ctx).pop();
                },
                child: const Text('Push to Stack'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stackState = ref.watch(stackManagerProvider);
    final notifier = ref.read(stackManagerProvider.notifier);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final items = stackState.items;
    final topItem = items.isNotEmpty ? items.last : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Top Stack Status & Trigger Doublers Checklist Banner
        _StackHeaderBanner(
          stackState: stackState,
          onOpenDoublers: () => TriggerDoublerSheet.show(context),
          onClearStack: items.isNotEmpty ? notifier.clearStack : null,
        ),

        // 2. Main LIFO Stack Cards Area (Top of Stack at index 0 of list!)
        Expanded(
          child: items.isEmpty
              ? _EmptyStackShowcase(
                  stackState: stackState,
                  onOpenDoublers: () => TriggerDoublerSheet.show(context),
                  onQuickCastEldrazi: () => notifier.castSpellCombo(
                    spellName: 'Eldrazi Titan Spell',
                    castTriggerText:
                        'On-Cast Trigger: Exile 2 target permanents / Draw 2 cards',
                  ),
                  onQuickAddTrigger: () => notifier.pushItem(
                    title: 'ETB / Attack Trigger',
                    subtitle: 'Triggered ability on the stack',
                    kind: StackItemKind.triggeredAbility,
                  ),
                  onQuickAddUlalek: () => notifier.pushItem(
                    title: 'Ulalek, Fused Atrocity Trigger',
                    subtitle:
                        'Pay {C}{C}: Copy all spells you control, then copy all other activated & triggered abilities!',
                    kind: StackItemKind.ulalekTrigger,
                  ),
                )
              : ReorderableListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
                  itemCount: items.length,
                  buildDefaultDragHandles: false,
                  // ignore: deprecated_member_use
                  onReorder: (oldIndex, newIndex) {
                    HapticFeedback.mediumImpact();
                    notifier.reorderVisualStack(oldIndex, newIndex);
                  },
                  proxyDecorator: (child, index, animation) {
                    return Material(
                      color: Colors.transparent,
                      elevation: 8,
                      shadowColor: Colors.black.withValues(alpha: 0.5),
                      child: child,
                    );
                  },
                  itemBuilder: (context, revIndex) {
                    // Render in LIFO order: `items.last` is at the TOP of the screen!
                    final actualIndex = items.length - 1 - revIndex;
                    final item = items[actualIndex];
                    final isTopOfStack = actualIndex == items.length - 1;
                    final isResolving = _resolvingIds.contains(item.id);

                    return Padding(
                      key: ValueKey('stack-item-${item.id}'),
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _AnimatedStackCard(
                        key: ValueKey('stack-card-${item.id}'),
                        item: item,
                        visualIndex: revIndex,
                        stackPositionNumber: actualIndex + 1,
                        totalEntries: items.length,
                        isTopOfStack: isTopOfStack,
                        isResolving: isResolving,
                        onResolveOne: () => _animateAndResolve(
                          item.id,
                          () => notifier.resolveOne(itemId: item.id),
                        ),
                        onResolveAllCount: () => _animateAndResolve(
                          item.id,
                          () => notifier.resolveEntireEntry(item.id),
                        ),
                        onUlalekCopyStack: () {
                          HapticFeedback.heavyImpact();
                          notifier.resolveUlalekCopyAll(ulalekItemId: item.id);
                        },
                        onDuplicateItem: () {
                          HapticFeedback.selectionClick();
                          notifier.duplicateEntry(item.id);
                        },
                        onMoveUp: !isTopOfStack
                            ? () => notifier.moveTowardTop(item.id)
                            : null,
                      ),
                    );
                  },
                ),
        ),

        // 3. Docked Bottom Stack Action & Quick-Add Bar
        Container(
          decoration: BoxDecoration(
            color: isDark ? theme.colorScheme.surface : Colors.white,
            border: Border(
              top: BorderSide(color: onSurface.withValues(alpha: 0.12)),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.08),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          padding: EdgeInsets.fromLTRB(
            12,
            10,
            12,
            12 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Center(
            heightFactor: 1.0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Quick-Add Chips Row
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _QuickPushChip(
                          key: const ValueKey('stack-add-eldrazi-combo-btn'),
                          icon: Icons.auto_fix_high_rounded,
                          label: '+ Cast Spell + Triggers',
                          color: AppTheme.lotusCyan,
                          onTap: () => notifier.castSpellCombo(
                            spellName: 'Eldrazi Spell',
                            castTriggerText: 'On-Cast Triggered Ability',
                          ),
                        ),
                        const SizedBox(width: 6),
                        _QuickPushChip(
                          key: const ValueKey('stack-cast-echoes-ulalek-btn'),
                          icon: Icons.all_inclusive_rounded,
                          label: '⚡ Cast Echoes (Double with Ulalek)',
                          color: AppTheme.lotusPink,
                          onTap: () {
                            HapticFeedback.heavyImpact();
                            notifier.castEchoesOfEternityWithUlalek();
                          },
                        ),
                        const SizedBox(width: 6),
                        _QuickPushChip(
                          key: const ValueKey('stack-add-trigger-btn'),
                          icon: Icons.bolt_rounded,
                          label:
                              '+ Trigger (${stackState.effectiveTriggerMultiplier}x)',
                          color: AppTheme.accentGold,
                          onTap: () => notifier.pushItem(
                            title: 'Triggered Ability',
                            subtitle:
                                'ETB / Cast / Attack Trigger on the Stack',
                            kind: StackItemKind.triggeredAbility,
                          ),
                        ),
                        const SizedBox(width: 6),
                        _QuickPushChip(
                          key: const ValueKey('stack-add-ulalek-btn'),
                          icon: Icons.all_inclusive_rounded,
                          label: '+ Ulalek {C}{C} Trigger',
                          color: AppTheme.lotusPink,
                          onTap: () => notifier.pushItem(
                            title: 'Ulalek, Fused Atrocity Trigger',
                            subtitle:
                                'Pay {C}{C}: Copy all spells you control, then copy all other activated & triggered abilities!',
                            kind: StackItemKind.ulalekTrigger,
                          ),
                        ),
                        const SizedBox(width: 6),
                        _QuickPushChip(
                          key: const ValueKey('stack-add-cascade-btn'),
                          icon: Icons.cyclone_rounded,
                          label: '+ Cascade Trigger',
                          color: AppTheme.buffEmerald,
                          onTap: () => notifier.pushItem(
                            title: 'Cascade Trigger',
                            subtitle:
                                'Exile cards until lower mana value and cast without paying its mana cost',
                            kind: StackItemKind.triggeredAbility,
                          ),
                        ),
                        const SizedBox(width: 6),
                        _QuickPushChip(
                          key: const ValueKey('stack-custom-spell-btn'),
                          icon: Icons.edit_note_rounded,
                          label: 'Custom…',
                          color: onSurface,
                          onTap: () => _promptCustomSpellOrTrigger(context),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Primary Bottom Controls: [Resolve Next (Top)]  [Ulalek Copy Stack]  [Trigger Doublers]
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          key: const ValueKey('resolve-top-of-stack-button'),
                          onPressed: topItem != null
                              ? () => _animateAndResolve(
                                    topItem.id,
                                    () => notifier.resolveOne(
                                      itemId: topItem.id,
                                    ),
                                  )
                              : null,
                          icon: const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 19,
                          ),
                          label: Text(
                            topItem != null
                                ? 'Resolve Next (${topItem.count > 1 ? "1 of ${topItem.count}" : "Top"})'
                                : 'Stack Empty',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 13.5,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.buffEmerald,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          key: const ValueKey('ulalek-copy-all-stack-button'),
                          onPressed: items.isNotEmpty
                              ? () {
                                  HapticFeedback.heavyImpact();
                                  notifier.resolveUlalekCopyAll();
                                }
                              : null,
                          icon: const Icon(
                            Icons.all_inclusive_rounded,
                            size: 18,
                          ),
                          label: const Text(
                            'Pay {C}{C} Copy Stack',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.lotusPink,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        key: const ValueKey('open-trigger-doublers-button'),
                        onPressed: () => TriggerDoublerSheet.show(context),
                        icon: Icon(
                          Icons.checklist_rtl_rounded,
                          size: 18,
                          color: stackState.effectiveTriggerMultiplier > 1 ||
                                  stackState.isUlalekActive
                              ? AppTheme.lotusPink
                              : onSurface,
                        ),
                        label: Text(
                          stackState.effectiveTriggerMultiplier > 1
                              ? '${stackState.effectiveTriggerMultiplier}x'
                              : 'Doublers',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 12.5,
                            color: stackState.effectiveTriggerMultiplier > 1 ||
                                    stackState.isUlalekActive
                                ? AppTheme.lotusPink
                                : onSurface,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 13,
                          ),
                          side: BorderSide(
                            color: stackState.effectiveTriggerMultiplier > 1 ||
                                    stackState.isUlalekActive
                                ? AppTheme.lotusPink
                                : onSurface.withValues(alpha: 0.25),
                            width: 1.4,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StackHeaderBanner extends StatelessWidget {
  const _StackHeaderBanner({
    required this.stackState,
    required this.onOpenDoublers,
    required this.onClearStack,
  });

  final StackManagerState stackState;
  final VoidCallback onOpenDoublers;
  final VoidCallback? onClearStack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final trigMult = stackState.effectiveTriggerMultiplier;
    final isEnhanced = trigMult > 1 ||
        stackState.isUlalekActive ||
        stackState.autoSpellCopiesCount > 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF121826) : const Color(0xFFEDF2F7),
        border: Border(
          bottom: BorderSide(color: onSurface.withValues(alpha: 0.12)),
        ),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 4,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _MiniMetricBadge(
                label: 'Spells',
                value: '${stackState.totalSpellsOnStack}',
                color: AppTheme.lotusCyan,
              ),
              const SizedBox(width: 6),
              _MiniMetricBadge(
                label: 'Triggers',
                value: '${stackState.totalAbilitiesOnStack}',
                color: AppTheme.accentGold,
              ),
              const SizedBox(width: 6),
              _MiniMetricBadge(
                label: 'Resolved',
                value: '${stackState.resolvedCountThisTurn}',
                color: AppTheme.buffEmerald,
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Active Trigger Doublers Pill
              InkWell(
                onTap: onOpenDoublers,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: isEnhanced
                        ? AppTheme.lotusPink.withValues(alpha: 0.18)
                        : onSurface.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isEnhanced
                          ? AppTheme.lotusPink
                          : onSurface.withValues(alpha: 0.16),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.bolt_rounded,
                        size: 14,
                        color: isEnhanced ? AppTheme.lotusPink : onSurface,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        isEnhanced
                            ? '${trigMult}x Triggers${stackState.isUlalekActive ? " + Ulalek" : ""}'
                            : 'Trigger Doublers (1x)',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: isEnhanced ? AppTheme.lotusPink : onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (onClearStack != null) ...[
                const SizedBox(width: 6),
                IconButton(
                  key: const ValueKey('clear-stack-button'),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Clear entire stack',
                  onPressed: onClearStack,
                  icon: const Icon(Icons.delete_sweep_outlined, size: 19),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniMetricBadge extends StatelessWidget {
  const _MiniMetricBadge({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: onSurface.withValues(alpha: 0.75),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedStackCard extends StatelessWidget {
  const _AnimatedStackCard({
    super.key,
    required this.item,
    required this.visualIndex,
    required this.stackPositionNumber,
    required this.totalEntries,
    required this.isTopOfStack,
    required this.isResolving,
    required this.onResolveOne,
    required this.onResolveAllCount,
    required this.onUlalekCopyStack,
    required this.onDuplicateItem,
    this.onMoveUp,
  });

  final StackCardItem item;
  final int visualIndex;
  final int stackPositionNumber;
  final int totalEntries;
  final bool isTopOfStack;
  final bool isResolving;
  final VoidCallback onResolveOne;
  final VoidCallback onResolveAllCount;
  final VoidCallback onUlalekCopyStack;
  final VoidCallback onDuplicateItem;
  final VoidCallback? onMoveUp;

  Color _resolveCardAccent(StackCardItem item) {
    final s = (item.sourceEngine ?? '').toLowerCase();
    final title = item.title.toLowerCase();

    // 1. Echoes of Eternity -> Electric Neon Cyan
    if (s.contains('echoes') || title.contains('echoes')) {
      return const Color(0xFF00E5FF);
    }
    // 2. Ulalek, Fused Atrocity -> Radiant Cosmic Magenta / Neon Lotus Pink
    if (s.contains('ulalek') ||
        title.contains('ulalek') ||
        item.kind == StackItemKind.ulalekTrigger) {
      return AppTheme.lotusPink;
    }
    // 3. Roaming Throne / Panharmonicon -> Radiant Artifact Amber Gold
    if (s.contains('roaming') ||
        s.contains('throne') ||
        s.contains('panharmonicon')) {
      return const Color(0xFFF59E0B);
    }
    // 4. Yarok / Greenwarden -> Emerald
    if (s.contains('yarok') || s.contains('greenwarden')) {
      return const Color(0xFF10B981);
    }
    // 5. Isshin / Wulfgar / Felix -> Crimson
    if (s.contains('isshin') || s.contains('wulfgar') || s.contains('felix')) {
      return const Color(0xFFEF4444);
    }
    // 6. Original Spell -> Sky Blue
    if (item.kind == StackItemKind.spell) {
      return const Color(0xFF38BDF8);
    }
    // 7. Original Trigger -> Amethyst Violet
    return const Color(0xFFA78BFA);
  }

  Color _resolveCardSecondary(StackCardItem item) {
    final s = (item.sourceEngine ?? '').toLowerCase();
    final title = item.title.toLowerCase();

    if (s.contains('echoes') || title.contains('echoes')) {
      return const Color(0xFF0284C7);
    }
    if (s.contains('ulalek') ||
        title.contains('ulalek') ||
        item.kind == StackItemKind.ulalekTrigger) {
      return const Color(0xFF9333EA);
    }
    if (s.contains('roaming') ||
        s.contains('throne') ||
        s.contains('panharmonicon')) {
      return const Color(0xFFD97706);
    }
    if (s.contains('yarok') || s.contains('greenwarden')) {
      return const Color(0xFF047857);
    }
    if (s.contains('isshin') || s.contains('wulfgar') || s.contains('felix')) {
      return const Color(0xFF991B1B);
    }
    if (item.kind == StackItemKind.spell) {
      return const Color(0xFF1D4ED8);
    }
    return const Color(0xFF6D28D9);
  }

  IconData _getSourceIcon(String source) {
    final s = source.toLowerCase();
    if (s.contains('ulalek')) return Icons.all_inclusive_rounded;
    if (s.contains('echoes')) return Icons.repeat_rounded;
    if (s.contains('roaming') || s.contains('throne')) return Icons.shield_rounded;
    if (s.contains('panharmonicon')) return Icons.bolt_rounded;
    if (s.contains('yarok') || s.contains('greenwarden')) return Icons.park_rounded;
    if (s.contains('original')) return Icons.auto_awesome_rounded;
    return Icons.auto_fix_high_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final accent = _resolveCardAccent(item);
    final secondary = _resolveCardSecondary(item);
    final isUlalek = item.kind == StackItemKind.ulalekTrigger;

    return AnimatedScale(
      scale: isResolving ? 0.86 : 1.0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeInBack,
      child: AnimatedOpacity(
        opacity: isResolving ? 0.0 : 1.0,
        duration: const Duration(milliseconds: 210),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark
                  ? [
                      accent.withValues(alpha: isTopOfStack ? 0.28 : 0.16),
                      secondary.withValues(alpha: isTopOfStack ? 0.16 : 0.08),
                      const Color(0xFF121724),
                    ]
                  : [
                      accent.withValues(alpha: isTopOfStack ? 0.18 : 0.10),
                      secondary.withValues(alpha: 0.06),
                      Colors.white,
                    ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isTopOfStack
                  ? accent
                  : accent.withValues(alpha: isDark ? 0.55 : 0.45),
              width: isTopOfStack ? 2.2 : 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(
                  alpha: isTopOfStack ? (isDark ? 0.34 : 0.22) : 0.10,
                ),
                blurRadius: isTopOfStack ? 18 : 8,
                spreadRadius: isTopOfStack ? 1 : 0,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Badge Row: [RESOLVES NEXT / POSITION] + [KIND] + [DRAG HANDLE] + [MOVE UP] + [×COUNT]
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: isTopOfStack
                              ? AppTheme.buffEmerald
                              : onSurface.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isTopOfStack
                              ? 'TOP OF STACK • RESOLVES NEXT'
                              : 'STACK #$stackPositionNumber OF $totalEntries',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6,
                            color: isTopOfStack ? Colors.black : onSurface,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(item.kind.icon, size: 11, color: accent),
                            const SizedBox(width: 3),
                            Text(
                              item.isCopy
                                  ? 'COPY • ${item.kind.label.toUpperCase()}'
                                  : item.kind.label.toUpperCase(),
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                color: accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Interactive Drag Handle for ReorderableListView:
                      ReorderableDragStartListener(
                        index: visualIndex,
                        child: Container(
                          margin: const EdgeInsets.only(right: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: onSurface.withValues(alpha: 0.09),
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(
                              color: onSurface.withValues(alpha: 0.22),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.drag_indicator_rounded,
                                size: 14,
                                color: onSurface.withValues(alpha: 0.85),
                              ),
                              const SizedBox(width: 2),
                              Text(
                                'DRAG',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                  color: onSurface.withValues(alpha: 0.85),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (onMoveUp != null)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints:
                              const BoxConstraints(minWidth: 26, minHeight: 26),
                          tooltip: 'Move higher on stack (resolve sooner)',
                          onPressed: onMoveUp,
                          icon: Icon(
                            Icons.arrow_upward_rounded,
                            size: 16,
                            color: onSurface.withValues(alpha: 0.7),
                          ),
                        ),
                      // Large ×Count Pill
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [accent, secondary],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.35),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: Text(
                          '×${item.count}',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: accent.computeLuminance() > 0.45
                                ? Colors.black
                                : Colors.white,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              // High-Contrast Prominent Source Provenance Banner:
              if (item.sourceEngine != null &&
                  item.sourceEngine!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
                  decoration: BoxDecoration(
                    color: isDark
                        ? accent.withValues(alpha: 0.22)
                        : accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: accent,
                      width: 1.6,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _getSourceIcon(item.sourceEngine!),
                          size: 13,
                          color: accent.computeLuminance() > 0.45
                              ? Colors.black
                              : Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'TRIGGER / SPELL SOURCE',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.70)
                                    : Colors.black.withValues(alpha: 0.60),
                              ),
                            ),
                            Text(
                              item.sourceEngine!.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.4,
                                color: isDark ? Colors.white : Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
              ],
              const SizedBox(height: 10),

              // Card Title & Rules Text
              Text(
                item.title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: onSurface,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                item.subtitle,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.32,
                  color: onSurface.withValues(alpha: 0.78),
                ),
              ),
              const SizedBox(height: 12),

              // Action Controls Row
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (isUlalek)
                    FilledButton.icon(
                      key: ValueKey('ulalek-card-resolve-${item.id}'),
                      onPressed: onUlalekCopyStack,
                      icon: const Icon(Icons.all_inclusive_rounded, size: 16),
                      label: const Text(
                        'Pay {C}{C}: Copy All Spells & Abilities!',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.lotusPink,
                        foregroundColor: Colors.white,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                    ),
                  FilledButton.tonalIcon(
                    key: ValueKey('resolve-one-stack-${item.id}'),
                    onPressed: onResolveOne,
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: Text(
                      item.count > 1
                          ? 'Resolve 1 (${item.count - 1} left)'
                          : (isUlalek ? 'Decline / Resolve' : 'Resolve Card'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          AppTheme.buffEmerald.withValues(alpha: 0.22),
                      foregroundColor:
                          isDark ? AppTheme.buffEmerald : const Color(0xFF047857),
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                  ),
                  if (item.count > 1)
                    OutlinedButton.icon(
                      key: ValueKey('resolve-all-stack-${item.id}'),
                      onPressed: onResolveAllCount,
                      icon: const Icon(Icons.done_all_rounded, size: 15),
                      label: Text(
                        'Resolve All ×${item.count}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                    ),
                  OutlinedButton.icon(
                    key: ValueKey('copy-stack-item-${item.id}'),
                    onPressed: onDuplicateItem,
                    icon: const Icon(Icons.copy_rounded, size: 14),
                    label: const Text(
                      'Copy (×2)',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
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

class _EmptyStackShowcase extends StatelessWidget {
  const _EmptyStackShowcase({
    required this.stackState,
    required this.onOpenDoublers,
    required this.onQuickCastEldrazi,
    required this.onQuickAddTrigger,
    required this.onQuickAddUlalek,
  });

  final StackManagerState stackState;
  final VoidCallback onOpenDoublers;
  final VoidCallback onQuickCastEldrazi;
  final VoidCallback onQuickAddTrigger;
  final VoidCallback onQuickAddUlalek;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppTheme.lotusPink.withValues(alpha: 0.25),
                      AppTheme.lotusCyan.withValues(alpha: 0.18),
                    ],
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppTheme.lotusPink.withValues(alpha: 0.55),
                    width: 1.6,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.lotusPink.withValues(alpha: 0.22),
                      blurRadius: 20,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.layers_rounded,
                  size: 34,
                  color: AppTheme.lotusPink,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'The Stack is Clear',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Visualize complex LIFO stacks, Trigger Doublers (Roaming Throne, Panharmonicon, Echoes of Eternity), and Ulalek {C}{C} loops as glowing cards that animate off the stack as they resolve.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: onSurface.withValues(alpha: 0.70),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.tonalIcon(
                onPressed: onOpenDoublers,
                icon: const Icon(Icons.checklist_rtl_rounded, size: 18),
                label: Text(
                  'Configure Trigger Doublers (${stackState.triggerMultiplierFormula})',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    avatar: const Icon(
                      Icons.auto_fix_high_rounded,
                      size: 16,
                      color: AppTheme.lotusCyan,
                    ),
                    label: const Text('Cast Eldrazi + Trigger'),
                    onPressed: onQuickCastEldrazi,
                  ),
                  ActionChip(
                    avatar: const Icon(
                      Icons.all_inclusive_rounded,
                      size: 16,
                      color: AppTheme.lotusPink,
                    ),
                    label: const Text('+ Ulalek {C}{C} Trigger'),
                    onPressed: onQuickAddUlalek,
                  ),
                  ActionChip(
                    avatar: const Icon(
                      Icons.bolt_rounded,
                      size: 16,
                      color: AppTheme.accentGold,
                    ),
                    label: const Text('+ ETB / Attack Trigger'),
                    onPressed: onQuickAddTrigger,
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

class _QuickPushChip extends StatelessWidget {
  const _QuickPushChip({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.50)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
