import 'package:flutter/foundation.dart';

import 'card_finish.dart';

/// Magic: The Gathering color identities for visual styling and stack grouping.
enum MtgColor {
  white('W', 'White'),
  blue('U', 'Blue'),
  black('B', 'Black'),
  red('R', 'Red'),
  green('G', 'Green'),
  colorless('C', 'Colorless');

  const MtgColor(this.code, this.label);

  final String code;
  final String label;

  static MtgColor fromCode(String code) {
    final normalized = code.trim().toUpperCase();
    return MtgColor.values.firstWhere(
      (c) => c.code == normalized,
      orElse: () => MtgColor.colorless,
    );
  }
}

/// Built-in Oracle text and tabletop activation behavior for common MTG
/// non-creature utility tokens (Treasure, Clue, Food, Blood, etc.).
@immutable
class UtilityTokenAbility {
  const UtilityTokenAbility({
    required this.oracleText,
    required this.activateLabel,
    required this.shortActivateLabel,
    required this.requiresTap,
    required this.sacrificesSelf,
  });

  final String oracleText;
  final String activateLabel;
  final String shortActivateLabel;
  final bool requiresTap;
  final bool sacrificesSelf;
}

const Map<String, UtilityTokenAbility> _builtinUtilityAbilities = {
  'treasure': UtilityTokenAbility(
    oracleText: '{T}, Sacrifice this artifact: Add one mana of any color.',
    activateLabel: 'Tap & Sacrifice 1 (+1 Mana)',
    shortActivateLabel: 'Tap & Sac 1',
    requiresTap: true,
    sacrificesSelf: true,
  ),
  'clue': UtilityTokenAbility(
    oracleText: '{2}, Sacrifice this artifact: Draw a card.',
    activateLabel: 'Pay {2} & Sacrifice 1 (Draw)',
    shortActivateLabel: 'Pay {2} & Sac',
    requiresTap: false,
    sacrificesSelf: true,
  ),
  'food': UtilityTokenAbility(
    oracleText: '{2}, {T}, Sacrifice this artifact: You gain 3 life.',
    activateLabel: 'Pay {2}, Tap & Sac 1 (+3 Life)',
    shortActivateLabel: '{2}, Tap & Sac',
    requiresTap: true,
    sacrificesSelf: true,
  ),
  'blood': UtilityTokenAbility(
    oracleText:
        '{1}, {T}, Discard a card, Sacrifice this artifact: Draw a card.',
    activateLabel: 'Pay {1}, Tap & Sac 1 (Loot)',
    shortActivateLabel: '{1}, Tap & Sac',
    requiresTap: true,
    sacrificesSelf: true,
  ),
  'map': UtilityTokenAbility(
    oracleText:
        '{1}, {T}, Sacrifice this artifact: Target creature you control explores.',
    activateLabel: 'Pay {1}, Tap & Sac 1 (Explore)',
    shortActivateLabel: '{1}, Tap & Sac',
    requiresTap: true,
    sacrificesSelf: true,
  ),
  'gold': UtilityTokenAbility(
    oracleText: 'Sacrifice this artifact: Add one mana of any color.',
    activateLabel: 'Sacrifice 1 (+1 Mana)',
    shortActivateLabel: 'Sac 1 (+Mana)',
    requiresTap: false,
    sacrificesSelf: true,
  ),
  'shard': UtilityTokenAbility(
    oracleText: '{2}, Sacrifice this enchantment: Scry 1, then draw a card.',
    activateLabel: 'Pay {2} & Sac 1 (Scry + Draw)',
    shortActivateLabel: 'Pay {2} & Sac',
    requiresTap: false,
    sacrificesSelf: true,
  ),
  'junk': UtilityTokenAbility(
    oracleText:
        '{T}, Sacrifice this artifact: Exile the top card of your library. You may play it this turn.',
    activateLabel: 'Tap & Sacrifice 1 (Impulse)',
    shortActivateLabel: 'Tap & Sac 1',
    requiresTap: true,
    sacrificesSelf: true,
  ),
  'powerstone': UtilityTokenAbility(
    oracleText:
        '{T}: Add {C}. This mana can\'t be spent to cast a nonartifact spell.',
    activateLabel: 'Tap 1 for {C}',
    shortActivateLabel: 'Tap for {C}',
    requiresTap: true,
    sacrificesSelf: false,
  ),
};

/// Represents a stack of identical tokens on the battlefield.
@immutable
class TokenGroup {
  TokenGroup({
    required this.id,
    required this.name,
    this.isCreature = true,
    this.basePower = 1,
    this.baseToughness = 1,
    List<MtgColor> colors = const [MtgColor.colorless],
    List<String> keywords = const [],
    this.count = 1,
    this.plusOneCounters = 0,
    this.isTapped = false,
    this.hasSummoningSickness = false,
    this.abilityText,
    this.artImageUrl,
    this.assignedPuckId,
    this.finish,
  })  : assert(count >= 0, 'Token count cannot be negative.'),
        colors = List.unmodifiable(_normalizeColors(colors)),
        keywords = List.unmodifiable(_normalizeKeywords(keywords));

  /// Stable UUID for UI list keys and Phase 2 Omni-Puck hardware binding.
  final String id;

  /// Display name of the token (e.g., "Soldier", "Goblin", "Angel", "Treasure").
  final String name;

  /// Whether this token is a creature with Power/Toughness.
  final bool isCreature;

  /// Printed/created base power before counters.
  final int basePower;

  /// Printed/created base toughness before counters.
  final int baseToughness;

  /// MTG color identity of the token (normalized & deduplicated).
  final List<MtgColor> colors;

  /// Ability keywords/phrases attached to this token (e.g., `["Hexproof", "Flying"]`).
  final List<String> keywords;

  /// Number of tokens currently in this stack.
  final int count;

  /// Net `+1/+1` counters on each token in this stack.
  final int plusOneCounters;

  /// Whether this stack of tokens is currently tapped.
  final bool isTapped;

  /// Whether newly created creature tokens currently have summoning sickness.
  final bool hasSummoningSickness;

  /// Optional custom or Scryfall-hydrated rules text.
  final String? abilityText;

  /// Optional Scryfall `art_crop` image URL for the token background.
  final String? artImageUrl;

  /// Optional Phase 2 ESP32-S3 "Omni-Puck" hardware identifier bound to this stack.
  final String? assignedPuckId;

  /// Optional per-token custom finish (e.g. [CardFinish.prismaticFoil] or [CardFinish.gildedGold]).
  /// If null, the token inherits the global finish from AppSettings.
  final CardFinish? finish;

  /// Looks up built-in utility activation metadata (Treasure, Clue, Food, etc.).
  UtilityTokenAbility? get utilityAbility =>
      _builtinUtilityAbilities[name.trim().toLowerCase()];

  /// Resolved rules text to display on non-creature / utility tokens.
  String? get resolvedAbilityText => abilityText ?? utilityAbility?.oracleText;

  /// Effective power including `+1/+1` counters.
  int get effectivePower => basePower + plusOneCounters;

  /// Effective toughness including `+1/+1` counters.
  int get effectiveToughness => baseToughness + plusOneCounters;

  /// Formatted effective `P/T` string (e.g., `"4/4"`).
  String get powerToughnessLabel => '$effectivePower/$effectiveToughness';

  /// Canonical signature of MTG characteristics + state used to merge identical stacks.
  String get mergeKey {
    final normalizedName = name.trim().toLowerCase();
    final colorCodes = colors.map((c) => c.code).join(',');
    final ptPart = isCreature ? '$basePower/$baseToughness' : 'non-creature';
    final sortedKeywords =
        keywords.map((k) => k.trim().toLowerCase()).toList()..sort();
    final kwPart = sortedKeywords.join(',');
    final resolvedFinish = finish ?? CardFinish.matte;
    final finishPart = '|finish:${resolvedFinish.name}';
    return '$normalizedName|$ptPart|$colorCodes|kw:$kwPart|counters:$plusOneCounters|tapped:$isTapped|sick:$hasSummoningSickness$finishPart';
  }

  /// Returns true if [other] represents identical tokens that can stack together
  /// without conflicting hardware puck bindings.
  bool canMergeWith(TokenGroup other) {
    if (mergeKey != other.mergeKey) return false;
    if (assignedPuckId != null &&
        other.assignedPuckId != null &&
        assignedPuckId != other.assignedPuckId) {
      return false;
    }
    return true;
  }

  TokenGroup copyWith({
    String? id,
    String? name,
    bool? isCreature,
    int? basePower,
    int? baseToughness,
    List<MtgColor>? colors,
    List<String>? keywords,
    int? count,
    int? plusOneCounters,
    bool? isTapped,
    bool? hasSummoningSickness,
    String? abilityText,
    bool clearAbilityText = false,
    String? artImageUrl,
    bool clearArtImageUrl = false,
    String? assignedPuckId,
    bool clearAssignedPuckId = false,
    CardFinish? finish,
    bool clearFinish = false,
  }) {
    return TokenGroup(
      id: id ?? this.id,
      name: name ?? this.name,
      isCreature: isCreature ?? this.isCreature,
      basePower: basePower ?? this.basePower,
      baseToughness: baseToughness ?? this.baseToughness,
      colors: colors ?? this.colors,
      keywords: keywords ?? this.keywords,
      count: count ?? this.count,
      plusOneCounters: plusOneCounters ?? this.plusOneCounters,
      isTapped: isTapped ?? this.isTapped,
      hasSummoningSickness: hasSummoningSickness ?? this.hasSummoningSickness,
      abilityText:
          clearAbilityText ? null : (abilityText ?? this.abilityText),
      artImageUrl:
          clearArtImageUrl ? null : (artImageUrl ?? this.artImageUrl),
      assignedPuckId: clearAssignedPuckId
          ? null
          : (assignedPuckId ?? this.assignedPuckId),
      finish: clearFinish ? null : (finish ?? this.finish),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'isCreature': isCreature,
      'basePower': basePower,
      'baseToughness': baseToughness,
      'colors': colors.map((c) => c.code).toList(),
      if (keywords.isNotEmpty) 'keywords': keywords,
      'count': count,
      'plusOneCounters': plusOneCounters,
      'isTapped': isTapped,
      if (hasSummoningSickness) 'hasSummoningSickness': true,
      if (abilityText != null) 'abilityText': abilityText,
      if (artImageUrl != null) 'artImageUrl': artImageUrl,
      if (assignedPuckId != null) 'assignedPuckId': assignedPuckId,
      if (finish != null) 'finish': finish!.name,
    };
  }

  factory TokenGroup.fromJson(Map<String, dynamic> json) {
    final rawColors = (json['colors'] as List<dynamic>?)
            ?.map((e) => MtgColor.fromCode(e as String))
            .toList() ??
        const [MtgColor.colorless];
    final rawKeywords = (json['keywords'] as List<dynamic>?)
            ?.map((e) => e as String)
            .toList() ??
        const <String>[];

    return TokenGroup(
      id: json['id'] as String,
      name: json['name'] as String,
      isCreature: json['isCreature'] as bool? ?? true,
      basePower: json['basePower'] as int? ?? 1,
      baseToughness: json['baseToughness'] as int? ?? 1,
      colors: rawColors,
      keywords: rawKeywords,
      count: ((json['count'] as int?) ?? 1).clamp(0, 1000000000),
      plusOneCounters: json['plusOneCounters'] as int? ?? 0,
      isTapped: json['isTapped'] as bool? ?? false,
      hasSummoningSickness: json['hasSummoningSickness'] as bool? ?? false,
      abilityText: json['abilityText'] as String?,
      artImageUrl: json['artImageUrl'] as String?,
      assignedPuckId: json['assignedPuckId'] as String?,
      finish: json['finish'] != null
          ? CardFinish.fromName(json['finish'] as String)
          : null,
    );
  }

  static List<MtgColor> _normalizeColors(List<MtgColor> input) {
    if (input.isEmpty) return const [MtgColor.colorless];
    final unique = input.toSet();
    if (unique.length > 1 && unique.contains(MtgColor.colorless)) {
      unique.remove(MtgColor.colorless);
    }
    final sorted = unique.toList()..sort((a, b) => a.index.compareTo(b.index));
    return sorted;
  }

  static List<String> _normalizeKeywords(List<String> input) {
    if (input.isEmpty) return const [];
    final seenLower = <String>{};
    final result = <String>[];
    for (final raw in input) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) continue;
      if (seenLower.add(trimmed.toLowerCase())) {
        result.add(trimmed);
      }
    }
    return result;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TokenGroup &&
        other.id == id &&
        other.name == name &&
        other.isCreature == isCreature &&
        other.basePower == basePower &&
        other.baseToughness == baseToughness &&
        listEquals(other.colors, colors) &&
        listEquals(other.keywords, keywords) &&
        other.count == count &&
        other.plusOneCounters == plusOneCounters &&
        other.isTapped == isTapped &&
        other.hasSummoningSickness == hasSummoningSickness &&
        other.abilityText == abilityText &&
        other.artImageUrl == artImageUrl &&
        other.assignedPuckId == assignedPuckId &&
        other.finish == finish;
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        isCreature,
        basePower,
        baseToughness,
        Object.hashAll(colors),
        Object.hashAll(keywords),
        count,
        plusOneCounters,
        isTapped,
        hasSummoningSickness,
        abilityText,
        artImageUrl,
        assignedPuckId,
        finish,
      );

  @override
  String toString() =>
      'TokenGroup($id, ${count}x $name ${isCreature ? powerToughnessLabel : "(artifact)"}, '
      'keywords: $keywords, counters: $plusOneCounters, tapped: $isTapped)';
}
