import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

/// Categories of items that can sit on the MTG Stack.
enum StackItemKind {
  spell(
    label: 'Spell',
    badgeLabel: 'SPELL ON STACK',
    icon: Icons.auto_fix_high_rounded,
    color: Color(0xFF00E5FF), // Electric Cyan
    secondaryColor: Color(0xFF2563EB),
  ),
  triggeredAbility(
    label: 'Triggered Ability',
    badgeLabel: 'TRIGGERED ABILITY',
    icon: Icons.bolt_rounded,
    color: Color(0xFFFFC83B), // Solar Gold
    secondaryColor: Color(0xFFF97316),
  ),
  ulalekTrigger(
    label: 'Ulalek Trigger',
    badgeLabel: 'ULALEK {C}{C} TRIGGER',
    icon: Icons.all_inclusive_rounded,
    color: Color(0xFFFF2E93), // Lotus Neon Pink / Eldrazi Magenta
    secondaryColor: Color(0xFF7928CA),
  ),
  activatedAbility(
    label: 'Activated Ability',
    badgeLabel: 'ACTIVATED ABILITY',
    icon: Icons.touch_app_rounded,
    color: Color(0xFF00F5A0), // Radiant Emerald
    secondaryColor: Color(0xFF059669),
  );

  const StackItemKind({
    required this.label,
    required this.badgeLabel,
    required this.icon,
    required this.color,
    required this.secondaryColor,
  });

  final String label;
  final String badgeLabel;
  final IconData icon;
  final Color color;
  final Color secondaryColor;
}

/// Categories of Trigger Doubler & Stack Copy engines.
enum TriggerDoublerCategory {
  eldraziAndSpells('Ulalek, Eldrazi & Spell Copiers'),
  etbAndPermanents('ETB & Permanent Trigger Doublers'),
  combatAndLegends('Combat, Legends & Activated Doublers');

  const TriggerDoublerCategory(this.title);
  final String title;
}

/// Known iconic MTG Trigger Doubler and Stack Copier cards (checklist items).
class MtgTriggerDoublerCard {
  const MtgTriggerDoublerCard({
    required this.id,
    required this.name,
    required this.manaCost,
    required this.category,
    required this.description,
    this.extraTriggers = 1,
    this.copiesSpells = 0,
    this.spawnsUlalekTrigger = false,
  });

  final String id;
  final String name;
  final String manaCost;
  final TriggerDoublerCategory category;
  final String description;

  /// How many additional times a triggered ability triggers (+1 = 2x total, +2 = 3x total).
  final int extraTriggers;

  /// How many spell copies this permanent automatically puts on the stack when a spell is cast.
  final int copiesSpells;

  /// Whether casting a spell also puts an Ulalek `{C}{C}` trigger on the stack.
  final bool spawnsUlalekTrigger;
}

const List<MtgTriggerDoublerCard> kKnownTriggerDoublerCards = [
  // 1. Ulalek, Eldrazi & Spell Copiers
  MtgTriggerDoublerCard(
    id: 'ulalek',
    name: 'Ulalek, Fused Atrocity',
    manaCost: '{C/W}{C/U}{C/B}{C/R}{C/G}',
    category: TriggerDoublerCategory.eldraziAndSpells,
    description:
        'Whenever you cast an Eldrazi spell, you may pay {C}{C}. If you do, copy all spells you control, then copy all other activated and triggered abilities you control.',
    extraTriggers: 0,
    spawnsUlalekTrigger: true,
  ),
  MtgTriggerDoublerCard(
    id: 'echoes_of_eternity',
    name: 'Echoes of Eternity',
    manaCost: '3{C}{C}{C}',
    category: TriggerDoublerCategory.eldraziAndSpells,
    description:
        'Colorless permanents trigger an additional time (+1 trigger), AND whenever you cast a colorless spell, copy it!',
    extraTriggers: 1,
    copiesSpells: 1,
  ),
  MtgTriggerDoublerCard(
    id: 'zhulodok',
    name: 'Zhulodok, Void Gorger',
    manaCost: '5{C}',
    category: TriggerDoublerCategory.eldraziAndSpells,
    description:
        'Colorless spells you cast from hand with mana value 7+ have "Cascade, Cascade" (adds 2 Cascade triggers).',
    extraTriggers: 1,
  ),
  MtgTriggerDoublerCard(
    id: 'veyran',
    name: 'Veyran, Voice of Duality',
    manaCost: '1UR',
    category: TriggerDoublerCategory.eldraziAndSpells,
    description:
        'Casting or copying an instant or sorcery causes triggered abilities of permanents you control to trigger an additional time (+1).',
    extraTriggers: 1,
  ),
  MtgTriggerDoublerCard(
    id: 'twinning_staff',
    name: 'Twinning Staff',
    manaCost: '3',
    category: TriggerDoublerCategory.eldraziAndSpells,
    description:
        'If you would copy a spell one or more times, copy it an additional time (+1 spell copy).',
    extraTriggers: 0,
    copiesSpells: 1,
  ),

  // 2. ETB & Permanent Trigger Doublers
  MtgTriggerDoublerCard(
    id: 'roaming_throne',
    name: 'Roaming Throne',
    manaCost: '4',
    category: TriggerDoublerCategory.etbAndPermanents,
    description:
        'Triggered abilities of other creatures you control of the chosen type trigger an additional time (+1 trigger).',
    extraTriggers: 1,
  ),
  MtgTriggerDoublerCard(
    id: 'panharmonicon',
    name: 'Panharmonicon',
    manaCost: '4',
    category: TriggerDoublerCategory.etbAndPermanents,
    description:
        'Artifact or creature entering causes triggered abilities of permanents you control to trigger an additional time (+1).',
    extraTriggers: 1,
  ),
  MtgTriggerDoublerCard(
    id: 'elesh_norn_mom',
    name: 'Elesh Norn, Mother of Machines',
    manaCost: '4W',
    category: TriggerDoublerCategory.etbAndPermanents,
    description:
        'Permanents entering the battlefield cause abilities of permanents you control to trigger an additional time (+1).',
    extraTriggers: 1,
  ),
  MtgTriggerDoublerCard(
    id: 'yarok',
    name: 'Yarok, the Desecrated',
    manaCost: '2BGU',
    category: TriggerDoublerCategory.etbAndPermanents,
    description:
        'Permanent entering the battlefield causes triggered abilities you control to trigger an additional time (+1).',
    extraTriggers: 1,
  ),
  MtgTriggerDoublerCard(
    id: 'virtue_of_knowledge',
    name: 'Virtue of Knowledge',
    manaCost: '4U',
    category: TriggerDoublerCategory.etbAndPermanents,
    description:
        'Permanents entering cause triggered abilities of permanents you control to trigger an additional time (+1).',
    extraTriggers: 1,
  ),
  MtgTriggerDoublerCard(
    id: 'fractured_realm',
    name: 'Fractured Realm (Mirror Room)',
    manaCost: '5U',
    category: TriggerDoublerCategory.etbAndPermanents,
    description:
        'If a triggered ability of a permanent you control triggers, that ability triggers an additional time (+1 to ALL triggers!).',
    extraTriggers: 1,
  ),
  MtgTriggerDoublerCard(
    id: 'ancient_greenwarden',
    name: 'Ancient Greenwarden',
    manaCost: '4GG',
    category: TriggerDoublerCategory.etbAndPermanents,
    description:
        'Land entering the battlefield (Landfall) triggers abilities an additional time (+1).',
    extraTriggers: 1,
  ),
  MtgTriggerDoublerCard(
    id: 'teysa_karlov',
    name: 'Teysa Karlov / Drivnod',
    manaCost: '2WB',
    category: TriggerDoublerCategory.etbAndPermanents,
    description:
        'Creature dying causes death triggers of permanents you control to trigger an additional time (+1).',
    extraTriggers: 1,
  ),

  // 3. Combat, Legends & Activated Doublers
  MtgTriggerDoublerCard(
    id: 'isshin',
    name: 'Isshin, Two Heavens as One',
    manaCost: 'RWB',
    category: TriggerDoublerCategory.combatAndLegends,
    description:
        'Creature attacking causes attack triggers of permanents you control to trigger an additional time (+1).',
    extraTriggers: 1,
  ),
  MtgTriggerDoublerCard(
    id: 'annie_joins_up',
    name: 'Annie Joins Up',
    manaCost: '1RGW',
    category: TriggerDoublerCategory.combatAndLegends,
    description:
        'Triggered abilities of Legendary creatures you control trigger an additional time (+1).',
    extraTriggers: 1,
  ),
  MtgTriggerDoublerCard(
    id: 'felix_five_boots',
    name: 'Felix Five-Boots',
    manaCost: '2BGU',
    category: TriggerDoublerCategory.combatAndLegends,
    description:
        'Creature dealing combat damage to a player causes triggered abilities to trigger an additional time (+1).',
    extraTriggers: 1,
  ),
  MtgTriggerDoublerCard(
    id: 'wulfgar',
    name: 'Wulfgar of Icewind Dale',
    manaCost: '3RG',
    category: TriggerDoublerCategory.combatAndLegends,
    description:
        'Creature attacking causes attack triggers to trigger an additional time (+1).',
    extraTriggers: 1,
  ),
  MtgTriggerDoublerCard(
    id: 'delney',
    name: 'Delney, Streetwise Lookout',
    manaCost: '2W',
    category: TriggerDoublerCategory.combatAndLegends,
    description:
        'Triggered abilities of creatures you control with power 2 or less trigger an additional time (+1).',
    extraTriggers: 1,
  ),
];

/// Represents a card/ability sitting on the Commander Stack.
/// Identical adjacent items merge their [count] (`×2`, `×4`, `×8`) so the stack
/// stays readable even during exponential Ulalek + Echoes loops.
@immutable
class StackCardItem {
  const StackCardItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.kind,
    this.sourceEngine,
    this.count = 1,
    this.isCopy = false,
    this.spawnsTokenName,
    this.spawnsPower = 1,
    this.spawnsToughness = 1,
  });

  final String id;
  final String title;
  final String subtitle;
  final StackItemKind kind;

  /// The specific doubler, engine, or cast event that produced this stack item
  /// (e.g. 'Echoes of Eternity', 'Ulalek, Fused Atrocity', 'Roaming Throne', 'Original Spell').
  final String? sourceEngine;

  final int count;
  final bool isCopy;
  final String? spawnsTokenName;
  final int spawnsPower;
  final int spawnsToughness;

  bool canMergeWith(StackCardItem other) {
    return title.toLowerCase() == other.title.toLowerCase() &&
        subtitle.toLowerCase() == other.subtitle.toLowerCase() &&
        kind == other.kind &&
        sourceEngine == other.sourceEngine &&
        isCopy == other.isCopy;
  }

  StackCardItem copyWith({
    String? id,
    String? title,
    String? subtitle,
    StackItemKind? kind,
    String? sourceEngine,
    int? count,
    bool? isCopy,
    String? spawnsTokenName,
    int? spawnsPower,
    int? spawnsToughness,
  }) {
    return StackCardItem(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      kind: kind ?? this.kind,
      sourceEngine: sourceEngine ?? this.sourceEngine,
      count: count ?? this.count,
      isCopy: isCopy ?? this.isCopy,
      spawnsTokenName: spawnsTokenName ?? this.spawnsTokenName,
      spawnsPower: spawnsPower ?? this.spawnsPower,
      spawnsToughness: spawnsToughness ?? this.spawnsToughness,
    );
  }
}

@immutable
class StackManagerState {
  const StackManagerState({
    this.items = const [],
    this.activeDoublerIds = const {},
    this.doublerCounts = const {},
    this.customTriggerMultiplier = 1,
    this.useCustomTriggerMultiplier = false,
    this.resolvedCountThisTurn = 0,
    this.lastActionSummary,
  });

  /// Ordered from Bottom of Stack (index 0) to Top of Stack (`items.last` resolves FIRST!).
  final List<StackCardItem> items;
  final Set<String> activeDoublerIds;

  /// Tracks how many copies of each doubler/engine are currently on the battlefield
  /// (e.g. 2 Echoes of Eternity when doubled by Ulalek, or multiple Roaming Thrones).
  final Map<String, int> doublerCounts;

  final int customTriggerMultiplier;
  final bool useCustomTriggerMultiplier;
  final int resolvedCountThisTurn;
  final String? lastActionSummary;

  /// Returns how many permanents of [cardId] are currently on the battlefield.
  int getDoublerCount(String cardId) {
    final count = doublerCounts[cardId];
    if (count != null) return count;
    return activeDoublerIds.contains(cardId) ? 1 : 0;
  }

  /// Number of Echoes of Eternity permanents currently on the battlefield.
  int get echoesCount => getDoublerCount('echoes_of_eternity');

  /// Total individual spells & abilities currently waiting on the stack.
  int get totalStackObjects =>
      items.fold<int>(0, (sum, item) => sum + item.count);

  int get totalSpellsOnStack => items
      .where((i) => i.kind == StackItemKind.spell)
      .fold<int>(0, (sum, i) => sum + i.count);

  int get totalAbilitiesOnStack => items
      .where((i) => i.kind != StackItemKind.spell)
      .fold<int>(0, (sum, i) => sum + i.count);

  /// How many times a triggered ability triggers (`1 + sum(extraTriggers * count)`).
  /// In MTG rules, multiple "triggers an additional time" effects add `+1` each
  /// (e.g. 2 Echoes of Eternity = `1 + 1 + 1 = 3x` triggers!).
  int get effectiveTriggerMultiplier {
    if (useCustomTriggerMultiplier) {
      return customTriggerMultiplier.clamp(1, 999);
    }
    var extra = 0;
    for (final id in activeDoublerIds) {
      final card =
          kKnownTriggerDoublerCards.where((c) => c.id == id).firstOrNull;
      if (card != null) {
        final count = getDoublerCount(id);
        extra += card.extraTriggers * count;
      }
    }
    return (1 + extra).clamp(1, 999);
  }

  /// How many copies of a spell are automatically added when cast (e.g. 2 Echoes of Eternity = 2 copies).
  int get autoSpellCopiesCount {
    var copies = 0;
    for (final id in activeDoublerIds) {
      final card =
          kKnownTriggerDoublerCards.where((c) => c.id == id).firstOrNull;
      if (card != null) {
        final count = getDoublerCount(id);
        copies += card.copiesSpells * count;
      }
    }
    return copies;
  }

  bool get isUlalekActive => activeDoublerIds.contains('ulalek');
  bool get isEchoesActive => echoesCount > 0;

  String get triggerMultiplierFormula {
    if (useCustomTriggerMultiplier) {
      return 'Custom Trigger Multiplier: ${effectiveTriggerMultiplier}x';
    }
    final active = kKnownTriggerDoublerCards
        .where((c) => activeDoublerIds.contains(c.id))
        .toList();
    if (active.isEmpty) return '1x Standard Triggers';

    final parts = <String>[
      '${effectiveTriggerMultiplier}x Triggers',
      if (autoSpellCopiesCount > 0)
        (echoesCount > 1
            ? '+$autoSpellCopiesCount Spells (${echoesCount}x Echoes on Board)'
            : '+$autoSpellCopiesCount Spell Copy'),
      if (isUlalekActive) 'Ulalek {C}{C} Active',
    ];
    return parts.join(' • ');
  }

  StackManagerState copyWith({
    List<StackCardItem>? items,
    Set<String>? activeDoublerIds,
    Map<String, int>? doublerCounts,
    int? customTriggerMultiplier,
    bool? useCustomTriggerMultiplier,
    int? resolvedCountThisTurn,
    String? lastActionSummary,
  }) {
    return StackManagerState(
      items: items ?? this.items,
      activeDoublerIds: activeDoublerIds ?? this.activeDoublerIds,
      doublerCounts: doublerCounts ?? this.doublerCounts,
      customTriggerMultiplier:
          customTriggerMultiplier ?? this.customTriggerMultiplier,
      useCustomTriggerMultiplier:
          useCustomTriggerMultiplier ?? this.useCustomTriggerMultiplier,
      resolvedCountThisTurn:
          resolvedCountThisTurn ?? this.resolvedCountThisTurn,
      lastActionSummary: lastActionSummary ?? this.lastActionSummary,
    );
  }
}

final stackManagerProvider =
    NotifierProvider<StackManagerNotifier, StackManagerState>(
  StackManagerNotifier.new,
);

class StackManagerNotifier extends Notifier<StackManagerState> {
  static const _uuid = Uuid();

  @override
  StackManagerState build() {
    return const StackManagerState();
  }

  void setDoublerCount(String cardId, int count) {
    final nextCounts = Map<String, int>.from(state.doublerCounts);
    final nextIds = Set<String>.from(state.activeDoublerIds);
    if (count <= 0) {
      nextCounts.remove(cardId);
      nextIds.remove(cardId);
    } else {
      nextCounts[cardId] = count;
      nextIds.add(cardId);
    }
    state = state.copyWith(
      doublerCounts: nextCounts,
      activeDoublerIds: nextIds,
      useCustomTriggerMultiplier: false,
    );
  }

  void incrementDoublerCount(String cardId) {
    final current = state.getDoublerCount(cardId);
    setDoublerCount(cardId, current + 1);
  }

  void decrementDoublerCount(String cardId) {
    final current = state.getDoublerCount(cardId);
    if (current > 1) {
      setDoublerCount(cardId, current - 1);
    } else {
      setDoublerCount(cardId, 0);
    }
  }

  void toggleTriggerDoubler(String cardId) {
    final current = state.getDoublerCount(cardId);
    if (current > 0) {
      setDoublerCount(cardId, 0);
    } else {
      setDoublerCount(cardId, 1);
    }
  }

  void setCustomTriggerMultiplier(int mult) {
    state = state.copyWith(
      customTriggerMultiplier: mult.clamp(1, 999),
      useCustomTriggerMultiplier: mult > 1,
    );
  }

  void resetDoublers() {
    state = state.copyWith(
      activeDoublerIds: const {},
      doublerCounts: const {},
      customTriggerMultiplier: 1,
      useCustomTriggerMultiplier: false,
    );
  }

  List<StackCardItem> _normalizeAndMerge(List<StackCardItem> raw) {
    final merged = <StackCardItem>[];
    for (final item in raw) {
      if (item.count <= 0) continue;
      if (merged.isNotEmpty && merged.last.canMergeWith(item)) {
        final prev = merged.removeLast();
        merged.add(
          prev.copyWith(
            count: (prev.count + item.count).clamp(1, 999999),
            isCopy: prev.isCopy || item.isCopy,
          ),
        );
      } else {
        merged.add(item);
      }
    }
    return merged;
  }

  /// Pushes a single item (or stack of items) onto the TOP of the stack.
  /// If [applyTriggerMultiplier] is true and the item is a Triggered Ability,
  /// automatically attributes extra triggers to active doubler cards.
  void pushItem({
    required String title,
    required String subtitle,
    required StackItemKind kind,
    String? sourceEngine,
    int count = 1,
    bool applyTriggerMultiplier = true,
  }) {
    final trigMult = state.effectiveTriggerMultiplier;
    final activeDoublers = kKnownTriggerDoublerCards
        .where((c) => state.activeDoublerIds.contains(c.id))
        .toList();

    final nextItems = List<StackCardItem>.from(state.items);

    if (applyTriggerMultiplier &&
        (kind == StackItemKind.triggeredAbility ||
            kind == StackItemKind.ulalekTrigger) &&
        trigMult > 1) {
      // 1. Base trigger
      nextItems.add(
        StackCardItem(
          id: 'stk-${_uuid.v4()}',
          title: title,
          subtitle: subtitle,
          kind: kind,
          sourceEngine: sourceEngine ?? 'Original Trigger',
          count: count,
        ),
      );

      // 2. Extra triggers from active trigger doublers
      for (final doubler in activeDoublers.where((d) => d.extraTriggers > 0)) {
        nextItems.add(
          StackCardItem(
            id: 'stk-${_uuid.v4()}',
            title: '$title (${doubler.name})',
            subtitle: 'Additional trigger from ${doubler.name}',
            kind: kind,
            sourceEngine: doubler.name,
            count: count * doubler.extraTriggers,
            isCopy: true,
          ),
        );
      }

      if (activeDoublers.isEmpty && trigMult > 1) {
        nextItems.add(
          StackCardItem(
            id: 'stk-${_uuid.v4()}',
            title: '$title (${trigMult}x Multiplier)',
            subtitle: 'Additional trigger from active trigger multiplier',
            kind: kind,
            sourceEngine: 'Trigger Multiplier (${trigMult}x)',
            count: count * (trigMult - 1),
            isCopy: true,
          ),
        );
      }
    } else {
      nextItems.add(
        StackCardItem(
          id: 'stk-${_uuid.v4()}',
          title: title,
          subtitle: subtitle,
          kind: kind,
          sourceEngine: sourceEngine ??
              (kind == StackItemKind.spell
                  ? 'Original Spell'
                  : (kind == StackItemKind.ulalekTrigger
                      ? 'Ulalek, Fused Atrocity'
                      : 'Original Trigger')),
          count: count,
        ),
      );
    }

    state = state.copyWith(
      items: _normalizeAndMerge(nextItems),
      lastActionSummary: 'Added $title to top of stack',
    );
  }

  /// Simulates casting a spell with all active Trigger Doublers, Echoes of Eternity,
  /// and Ulalek triggers automatically placed on the stack in legal LIFO order,
  /// with each card clearly tagged with the exact doubler or engine that created it!
  void castSpellCombo({
    required String spellName,
    String? castTriggerText,
  }) {
    final trigMult = state.effectiveTriggerMultiplier;
    final activeDoublers = kKnownTriggerDoublerCards
        .where((c) => state.activeDoublerIds.contains(c.id))
        .toList();
    final spellCopies = state.autoSpellCopiesCount;
    final hasUlalek = state.isUlalekActive;

    final additions = <StackCardItem>[
      // 1. Bottom: Original Spell Cast
      StackCardItem(
        id: 'stk-${_uuid.v4()}',
        title: spellName,
        subtitle: 'Original Spell on Stack',
        kind: StackItemKind.spell,
        sourceEngine: 'Original Spell',
        count: 1,
      ),
    ];

    // 2. Spell copies from active cards (e.g. Echoes of Eternity / Twinning Staff)
    for (final doubler in activeDoublers.where((d) => d.copiesSpells > 0)) {
      final count = state.getDoublerCount(doubler.id);
      final totalCopies = doubler.copiesSpells * count;
      additions.add(
        StackCardItem(
          id: 'stk-${_uuid.v4()}',
          title: 'Copy of $spellName',
          subtitle: count > 1
              ? 'Colorless spell copies created by ${doubler.name} ($count on board)'
              : 'Colorless spell copy created by ${doubler.name}',
          kind: StackItemKind.spell,
          sourceEngine: count > 1 ? '${doubler.name} (×$count)' : doubler.name,
          count: totalCopies,
          isCopy: true,
        ),
      );
    }
    if (activeDoublers.every((d) => d.copiesSpells == 0) && spellCopies > 0) {
      additions.add(
        StackCardItem(
          id: 'stk-${_uuid.v4()}',
          title: 'Copy of $spellName',
          subtitle: 'Spell copy on stack',
          kind: StackItemKind.spell,
          sourceEngine: 'Spell Copier',
          count: spellCopies,
          isCopy: true,
        ),
      );
    }

    // 3. Any Cast Trigger on the spell itself (split by creating doubler!)
    if (castTriggerText != null && castTriggerText.trim().isNotEmpty) {
      additions.add(
        StackCardItem(
          id: 'stk-${_uuid.v4()}',
          title: '$spellName — Cast Trigger',
          subtitle: castTriggerText.trim(),
          kind: StackItemKind.triggeredAbility,
          sourceEngine: 'Original Cast Trigger',
          count: 1,
        ),
      );

      for (final doubler in activeDoublers.where((d) => d.extraTriggers > 0)) {
        final count = state.getDoublerCount(doubler.id);
        final totalTriggers = doubler.extraTriggers * count;
        additions.add(
          StackCardItem(
            id: 'stk-${_uuid.v4()}',
            title: '$spellName — Trigger (${doubler.name})',
            subtitle: count > 1
                ? 'Additional triggers from ${doubler.name} ($count on board)'
                : 'Additional trigger from ${doubler.name}',
            kind: StackItemKind.triggeredAbility,
            sourceEngine:
                count > 1 ? '${doubler.name} (×$count)' : doubler.name,
            count: totalTriggers,
            isCopy: true,
          ),
        );
      }

      if (activeDoublers.isEmpty && trigMult > 1) {
        additions.add(
          StackCardItem(
            id: 'stk-${_uuid.v4()}',
            title: '$spellName — Trigger (${trigMult}x)',
            subtitle: 'Additional trigger from ${trigMult}x multiplier',
            kind: StackItemKind.triggeredAbility,
            sourceEngine: 'Trigger Multiplier',
            count: trigMult - 1,
            isCopy: true,
          ),
        );
      }
    }

    // 4. Ulalek Trigger(s) (multiplied if Echoes/Roaming Throne is active!)
    if (hasUlalek) {
      additions.add(
        StackCardItem(
          id: 'stk-${_uuid.v4()}',
          title: 'Ulalek, Fused Atrocity Trigger',
          subtitle:
              'Pay {C}{C}: Copy all spells you control, then copy all other activated & triggered abilities!',
          kind: StackItemKind.ulalekTrigger,
          sourceEngine: 'Ulalek, Fused Atrocity',
          count: 1,
        ),
      );

      for (final doubler in activeDoublers.where((d) => d.extraTriggers > 0)) {
        final count = state.getDoublerCount(doubler.id);
        final totalTriggers = doubler.extraTriggers * count;
        additions.add(
          StackCardItem(
            id: 'stk-${_uuid.v4()}',
            title: 'Ulalek Trigger (${doubler.name})',
            subtitle: count > 1
                ? 'Additional Ulalek {C}{C} triggers created by ${doubler.name} ($count on board)'
                : 'Additional Ulalek {C}{C} trigger created by ${doubler.name}',
            kind: StackItemKind.ulalekTrigger,
            sourceEngine:
                count > 1 ? '${doubler.name} (×$count)' : doubler.name,
            count: totalTriggers,
            isCopy: true,
          ),
        );
      }
    }

    final nextItems = _normalizeAndMerge([...state.items, ...additions]);
    state = state.copyWith(
      items: nextItems,
      lastActionSummary:
          'Cast $spellName (${trigMult}x triggers${hasUlalek ? " + Ulalek" : ""})',
    );
  }

  /// Casts Echoes of Eternity when Ulalek is on the battlefield:
  /// 1. Pushes Echoes of Eternity as a Colorless Kindred Enchantment spell on the stack
  /// 2. Ulalek triggers! Pushes Ulalek {C}{C} Trigger on top of Echoes!
  /// 3. When Ulalek resolves (via Pay {C}{C}), Echoes is duplicated on the stack!
  /// 4. As each Echoes resolves, it enters the battlefield and increases active Echoes count!
  void castEchoesOfEternityWithUlalek() {
    // Ensure Ulalek is active:
    if (!state.isUlalekActive) {
      setDoublerCount('ulalek', 1);
    }

    final additions = <StackCardItem>[
      const StackCardItem(
        id: 'stk-echoes-spell-orig',
        title: 'Echoes of Eternity',
        subtitle:
            'Colorless Kindred Enchantment — Eldrazi (Spell on Stack)',
        kind: StackItemKind.spell,
        sourceEngine: 'Original Spell',
        count: 1,
      ),
      const StackCardItem(
        id: 'stk-ulalek-trigger-echoes',
        title: 'Ulalek, Fused Atrocity Trigger',
        subtitle:
            'Pay {C}{C}: Copy all spells you control (copies Echoes of Eternity!), then copy all other abilities!',
        kind: StackItemKind.ulalekTrigger,
        sourceEngine: 'Ulalek, Fused Atrocity',
        count: 1,
      ),
    ];

    state = state.copyWith(
      items: _normalizeAndMerge([...state.items, ...additions]),
      lastActionSummary:
          'Cast Echoes of Eternity with Ulalek! Ulalek {C}{C} trigger is waiting on top!',
    );
  }

  /// Resolves an Ulalek `{C}{C}` trigger (or Strionic/Lithoform stack copy):
  /// 1. Consumes 1 Ulalek trigger if one is on top (or at [ulalekItemId])
  /// 2. Copies ALL spells you control currently on the stack
  /// 3. Copies ALL other activated and triggered abilities you control on the stack!
  /// Each cloned item is clearly tagged with `sourceEngine: Ulalek {C}{C} (Stack Copy)`.
  void resolveUlalekCopyAll({String? ulalekItemId}) {
    if (state.items.isEmpty) return;

    final working = List<StackCardItem>.from(state.items);

    // Find the Ulalek trigger being resolved (defaults to top-most Ulalek trigger if present)
    var targetIdx = -1;
    if (ulalekItemId != null) {
      targetIdx = working.indexWhere((i) => i.id == ulalekItemId);
    } else {
      targetIdx = working.lastIndexWhere(
        (i) => i.kind == StackItemKind.ulalekTrigger,
      );
    }

    if (targetIdx >= 0) {
      final target = working[targetIdx];
      if (target.count > 1) {
        working[targetIdx] = target.copyWith(count: target.count - 1);
      } else {
        working.removeAt(targetIdx);
      }
    }

    // Ulalek Oracle Rule:
    // "Copy all spells you control, then copy all other activated and triggered abilities you control."
    // Because abilities are copied SECOND, they end up on TOP of the copied spells!
    final copiedSpells = <StackCardItem>[];
    final copiedAbilities = <StackCardItem>[];

    for (final item in working) {
      if (item.kind == StackItemKind.spell) {
        copiedSpells.add(
          item.copyWith(
            id: 'stk-${_uuid.v4()}',
            isCopy: true,
            sourceEngine: 'Ulalek {C}{C} (Stack Copy)',
            subtitle: 'Cloned by Ulalek {C}{C}',
          ),
        );
      } else {
        copiedAbilities.add(
          item.copyWith(
            id: 'stk-${_uuid.v4()}',
            isCopy: true,
            sourceEngine: 'Ulalek {C}{C} (Stack Copy)',
            subtitle: 'Cloned by Ulalek {C}{C}',
          ),
        );
      }
    }

    final nextItems = _normalizeAndMerge([
      ...working,
      ...copiedSpells,
      ...copiedAbilities,
    ]);

    state = state.copyWith(
      items: nextItems,
      resolvedCountThisTurn: state.resolvedCountThisTurn + 1,
      lastActionSummary:
          'Ulalek {C}{C} Resolved! Copied all spells & abilities on the stack!',
    );
  }

  /// Reorders the stack by moving the item at visual index [oldVisualIndex]
  /// to [newVisualIndex]. Visual index 0 is the TOP of the stack (LIFO order).
  void reorderVisualStack(int oldVisualIndex, int newVisualIndex) {
    if (state.items.isEmpty) return;
    final visualList = state.items.reversed.toList();
    if (oldVisualIndex < 0 || oldVisualIndex >= visualList.length) return;
    if (newVisualIndex < 0) newVisualIndex = 0;
    if (newVisualIndex > visualList.length) newVisualIndex = visualList.length;
    if (oldVisualIndex < newVisualIndex) {
      newVisualIndex -= 1;
    }
    final item = visualList.removeAt(oldVisualIndex);
    visualList.insert(newVisualIndex, item);
    state = state.copyWith(
      items: visualList.reversed.toList(),
      lastActionSummary: 'Reordered stack: ${item.title}',
    );
  }

  /// Resolves 1 count from the specified item (or the TOP of the stack if [itemId] is omitted).
  void resolveOne({String? itemId}) {
    if (state.items.isEmpty) return;
    final working = List<StackCardItem>.from(state.items);
    final idx = itemId != null
        ? working.indexWhere((i) => i.id == itemId)
        : working.length - 1;
    if (idx < 0 || idx >= working.length) return;

    final current = working[idx];
    if (current.count > 1) {
      working[idx] = current.copyWith(count: current.count - 1);
    } else {
      working.removeAt(idx);
    }

    // If Echoes of Eternity or Ulalek was a spell resolving onto the battlefield,
    // automatically increment its active count on the battlefield!
    if (current.kind == StackItemKind.spell &&
        current.title.toLowerCase().contains('echoes of eternity')) {
      incrementDoublerCount('echoes_of_eternity');
    } else if (current.kind == StackItemKind.spell &&
        current.title.toLowerCase().contains('ulalek')) {
      incrementDoublerCount('ulalek');
    }

    state = state.copyWith(
      items: _normalizeAndMerge(working),
      resolvedCountThisTurn: state.resolvedCountThisTurn + 1,
      lastActionSummary: (current.kind == StackItemKind.spell &&
              current.title.toLowerCase().contains('echoes of eternity'))
          ? 'Echoes of Eternity entered battlefield! (${state.echoesCount}x active on board)'
          : 'Resolved ${current.title}',
    );
  }

  /// Resolves the entire stack of a specific card entry at [itemId].
  void resolveEntireEntry(String itemId) {
    final idx = state.items.indexWhere((i) => i.id == itemId);
    if (idx < 0) return;
    final removed = state.items[idx];
    final working = List<StackCardItem>.from(state.items)..removeAt(idx);

    if (removed.kind == StackItemKind.spell &&
        removed.title.toLowerCase().contains('echoes of eternity')) {
      setDoublerCount(
        'echoes_of_eternity',
        state.echoesCount + removed.count,
      );
    } else if (removed.kind == StackItemKind.spell &&
        removed.title.toLowerCase().contains('ulalek')) {
      setDoublerCount(
        'ulalek',
        state.getDoublerCount('ulalek') + removed.count,
      );
    }

    state = state.copyWith(
      items: _normalizeAndMerge(working),
      resolvedCountThisTurn: state.resolvedCountThisTurn + removed.count,
      lastActionSummary: 'Resolved all ${removed.count}× ${removed.title}',
    );
  }

  /// Duplicates a specific item on the stack (e.g. Return the Favor / Lithoform Engine / Strionic Resonator).
  void duplicateEntry(String itemId) {
    final idx = state.items.indexWhere((i) => i.id == itemId);
    if (idx < 0) return;
    final target = state.items[idx];
    final working = List<StackCardItem>.from(state.items);
    working[idx] = target.copyWith(
      count: (target.count * 2).clamp(1, 999999),
      isCopy: true,
    );

    state = state.copyWith(
      items: _normalizeAndMerge(working),
      lastActionSummary: 'Copied ${target.title} (now ×${target.count * 2})',
    );
  }

  /// Moves a stack item 1 step closer to the top of the stack (for ordering simultaneous triggers).
  void moveTowardTop(String itemId) {
    final idx = state.items.indexWhere((i) => i.id == itemId);
    if (idx < 0 || idx >= state.items.length - 1) return;
    final working = List<StackCardItem>.from(state.items);
    final item = working.removeAt(idx);
    working.insert(idx + 1, item);
    state = state.copyWith(items: _normalizeAndMerge(working));
  }

  void clearStack() {
    state = state.copyWith(
      items: const [],
      resolvedCountThisTurn: 0,
      lastActionSummary: 'Stack cleared',
    );
  }
}
