import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/models/token_group.dart';
import 'app_settings_notifier.dart' show appSettingsPersistenceEnabledProvider;
import 'board_reducer.dart' show canonicalizeTokenNoun;

const String _kEnhancersPrefsKey = 'board_state_companion.enhancers.v1';

/// Known iconic MTG token doubler and enhancer cards.
class MtgEnhancerCard {
  const MtgEnhancerCard({
    required this.id,
    required this.name,
    required this.manaCost,
    required this.description,
    required this.multiplier,
    this.doublesCounters = false,
    this.creaturesOnly = false,
  });

  final String id;
  final String name;
  final String manaCost;
  final String description;
  final int multiplier;
  final bool doublesCounters;
  final bool creaturesOnly;
}

const List<MtgEnhancerCard> kKnownEnhancerCards = [
  MtgEnhancerCard(
    id: 'parallel_lives',
    name: 'Parallel Lives',
    manaCost: '3G',
    description: 'If an effect would create tokens, creates twice as many.',
    multiplier: 2,
  ),
  MtgEnhancerCard(
    id: 'anointed_procession',
    name: 'Anointed Procession',
    manaCost: '3W',
    description: 'If an effect would create tokens, creates twice as many.',
    multiplier: 2,
  ),
  MtgEnhancerCard(
    id: 'doubling_season',
    name: 'Doubling Season',
    manaCost: '4G',
    description: 'Doubles tokens created AND doubles counters put on permanents.',
    multiplier: 2,
    doublesCounters: true,
  ),
  MtgEnhancerCard(
    id: 'mondrak',
    name: 'Mondrak, Glory Dominus',
    manaCost: '2WW',
    description: 'Phyrexian token doubler (creates twice as many).',
    multiplier: 2,
  ),
  MtgEnhancerCard(
    id: 'ojer_taq',
    name: 'Ojer Taq, Deepest Foundation',
    manaCost: '4WW',
    description: 'God of Civilizations (triples creature tokens: 3x!).',
    multiplier: 3,
    creaturesOnly: true,
  ),
  MtgEnhancerCard(
    id: 'adrix_and_nev',
    name: 'Adrix and Nev, Twincasters',
    manaCost: '2GU',
    description: 'Simic token doubler (creates twice as many).',
    multiplier: 2,
  ),
  MtgEnhancerCard(
    id: 'primal_vigor',
    name: 'Primal Vigor',
    manaCost: '4G',
    description: 'Doubles all tokens and +1/+1 counters.',
    multiplier: 2,
    doublesCounters: true,
  ),
];

/// How a Power/Toughness multiplier card scales creature stats on the board.
enum PtScalingMode {
  /// +X/+X based on fellowship counters for a chosen creature type (Banner of Kinship).
  fellowshipCounters,

  /// +(N-1)/+0 where N is creatures sharing a type (Shared Animosity).
  perOtherSameTypePowerOnly,

  /// +(N-1)/+(N-1) where N is creatures sharing a type (Coat of Arms).
  perOtherSameTypeBoth,

  /// +N/+N where N is total creatures you control (Craterhoof Behemoth).
  perTotalCreaturesBoth,

  /// Doubles effective Power & Toughness (Unnatural Growth).
  doublePowerAndToughness,
}

/// Known iconic MTG Power/Toughness multiplier & tribal scaling cards.
class MtgPtMultiplierCard {
  const MtgPtMultiplierCard({
    required this.id,
    required this.name,
    required this.manaCost,
    required this.description,
    required this.badgeLabel,
    required this.mode,
  });

  final String id;
  final String name;
  final String manaCost;
  final String description;
  final String badgeLabel;
  final PtScalingMode mode;
}

const List<MtgPtMultiplierCard> kKnownPtMultiplierCards = [
  MtgPtMultiplierCard(
    id: 'banner_of_kinship',
    name: 'Banner of Kinship',
    manaCost: '5',
    description:
        'Chosen creature type gets +1/+1 for each fellowship counter on it.',
    badgeLabel: '+X/+X',
    mode: PtScalingMode.fellowshipCounters,
  ),
  MtgPtMultiplierCard(
    id: 'shared_animosity',
    name: 'Shared Animosity',
    manaCost: '2R',
    description:
        'Attacking creatures get +1/+0 for each other creature sharing a type.',
    badgeLabel: '+(N-1)/+0',
    mode: PtScalingMode.perOtherSameTypePowerOnly,
  ),
  MtgPtMultiplierCard(
    id: 'coat_of_arms',
    name: 'Coat of Arms',
    manaCost: '5',
    description:
        'Each creature gets +1/+1 for each other creature sharing a type.',
    badgeLabel: '+(N-1)/+(N-1)',
    mode: PtScalingMode.perOtherSameTypeBoth,
  ),
  MtgPtMultiplierCard(
    id: 'craterhoof_behemoth',
    name: 'Craterhoof Behemoth',
    manaCost: '5GGG',
    description:
        'Creatures you control gain Trample and +X/+X (X = creatures you control).',
    badgeLabel: '+N/+N',
    mode: PtScalingMode.perTotalCreaturesBoth,
  ),
  MtgPtMultiplierCard(
    id: 'unnatural_growth',
    name: 'Unnatural Growth',
    manaCost: '1GGGG',
    description:
        'Doubles the power and toughness of each creature you control.',
    badgeLabel: '2x P/T',
    mode: PtScalingMode.doublePowerAndToughness,
  ),
];

@immutable
class TokenEnhancersState {
  const TokenEnhancersState({
    this.activeCardIds = const {},
    this.customMultiplier = 1,
    this.useCustomMultiplier = false,
    this.activePtCardIds = const {},
    this.bannerFellowshipCounters = 1,
    this.bannerChosenType,
    this.sharedAnimosityAttackingOnly = false,
    this.customPowerBonus = 0,
    this.customToughnessBonus = 0,
    this.customAnthemType,
  });

  factory TokenEnhancersState.fromJson(Map<String, dynamic> json) {
    return TokenEnhancersState(
      activeCardIds: (json['activeCardIds'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toSet(),
      customMultiplier: (json['customMultiplier'] as int? ?? 1).clamp(1, 1000000),
      useCustomMultiplier: json['useCustomMultiplier'] as bool? ?? false,
      activePtCardIds: (json['activePtCardIds'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toSet(),
      bannerFellowshipCounters:
          (json['bannerFellowshipCounters'] as int? ?? 1).clamp(0, 9999),
      bannerChosenType: json['bannerChosenType'] as String?,
      sharedAnimosityAttackingOnly:
          json['sharedAnimosityAttackingOnly'] as bool? ?? false,
      customPowerBonus: (json['customPowerBonus'] as int? ?? 0).clamp(-99, 999),
      customToughnessBonus:
          (json['customToughnessBonus'] as int? ?? 0).clamp(-99, 999),
      customAnthemType: json['customAnthemType'] as String?,
    );
  }

  final Set<String> activeCardIds;
  final int customMultiplier;
  final bool useCustomMultiplier;

  /// Active Power/Toughness multiplier card IDs (e.g. Banner of Kinship, Shared Animosity).
  final Set<String> activePtCardIds;

  /// Number of fellowship counters on Banner of Kinship.
  final int bannerFellowshipCounters;

  /// Chosen creature type for Banner of Kinship (`null` applies to all creatures).
  final String? bannerChosenType;

  /// When true, Shared Animosity only counts tapped (attacking) creatures.
  final bool sharedAnimosityAttackingOnly;

  /// Custom Lord / Anthem power bonus.
  final int customPowerBonus;

  /// Custom Lord / Anthem toughness bonus.
  final int customToughnessBonus;

  /// Optional creature type scope for the custom Lord / Anthem (`null` = all creatures).
  final String? customAnthemType;

  /// Effective token multiplier computed from active cards (or custom setting).
  int get effectiveMultiplier {
    if (useCustomMultiplier) {
      return customMultiplier.clamp(1, 1000000);
    }
    if (activeCardIds.isEmpty) return 1;

    var total = 1;
    for (final cardId in activeCardIds) {
      final card = kKnownEnhancerCards.where((c) => c.id == cardId).firstOrNull;
      if (card != null) {
        total *= card.multiplier;
      }
    }
    return total.clamp(1, 1000000);
  }

  /// Whether any Power/Toughness multiplier or custom anthem is active.
  bool get hasActivePtModifiers =>
      activePtCardIds.isNotEmpty ||
      customPowerBonus != 0 ||
      customToughnessBonus != 0;

  /// Whether either a token quantity doubler or a P/T multiplier is active.
  bool get hasAnyActiveEnhancer =>
      effectiveMultiplier > 1 || hasActivePtModifiers;

  /// Computes the P/T adjustment for [group] given all [allGroups] on the board.
  ({int powerDelta, int toughnessDelta, int ptMultiplier}) computePtAdjustment(
    TokenGroup group,
    List<TokenGroup> allGroups,
  ) {
    if (!group.isCreature || !hasActivePtModifiers) {
      return (powerDelta: 0, toughnessDelta: 0, ptMultiplier: 1);
    }

    final boardGroups = allGroups.isEmpty ? [group] : allGroups;
    final groupCanonical = canonicalizeTokenNoun(group.name);

    var totalCreatures = 0;
    var sameTypeCount = 0;
    var tappedSameTypeCount = 0;
    for (final g in boardGroups) {
      if (!g.isCreature) continue;
      totalCreatures += g.count;
      if (canonicalizeTokenNoun(g.name) == groupCanonical) {
        sameTypeCount += g.count;
        if (g.isTapped) {
          tappedSameTypeCount += g.count;
        }
      }
    }
    if (sameTypeCount == 0) {
      sameTypeCount = group.count;
      if (group.isTapped) tappedSameTypeCount = group.count;
    }
    if (totalCreatures == 0) {
      totalCreatures = group.count;
    }

    var powerDelta = 0;
    var toughnessDelta = 0;
    var ptMultiplier = 1;

    for (final cardId in activePtCardIds) {
      final card =
          kKnownPtMultiplierCards.where((c) => c.id == cardId).firstOrNull;
      if (card == null) continue;

      switch (card.mode) {
        case PtScalingMode.fellowshipCounters:
          final matchesType = bannerChosenType == null ||
              bannerChosenType!.trim().isEmpty ||
              canonicalizeTokenNoun(bannerChosenType!) == groupCanonical;
          if (matchesType) {
            powerDelta += bannerFellowshipCounters;
            toughnessDelta += bannerFellowshipCounters;
          }
        case PtScalingMode.perOtherSameTypePowerOnly:
          if (sharedAnimosityAttackingOnly) {
            if (group.isTapped) {
              powerDelta += math.max(0, tappedSameTypeCount - 1);
            }
          } else {
            powerDelta += math.max(0, sameTypeCount - 1);
          }
        case PtScalingMode.perOtherSameTypeBoth:
          final bonus = math.max(0, sameTypeCount - 1);
          powerDelta += bonus;
          toughnessDelta += bonus;
        case PtScalingMode.perTotalCreaturesBoth:
          powerDelta += totalCreatures;
          toughnessDelta += totalCreatures;
        case PtScalingMode.doublePowerAndToughness:
          ptMultiplier *= 2;
      }
    }

    if (customPowerBonus != 0 || customToughnessBonus != 0) {
      final matchesAnthem = customAnthemType == null ||
          customAnthemType!.trim().isEmpty ||
          canonicalizeTokenNoun(customAnthemType!) == groupCanonical;
      if (matchesAnthem) {
        powerDelta += customPowerBonus;
        toughnessDelta += customToughnessBonus;
      }
    }

    return (
      powerDelta: powerDelta,
      toughnessDelta: toughnessDelta,
      ptMultiplier: ptMultiplier,
    );
  }

  /// Computes the effective `(power, toughness)` for [group] including counters
  /// and active P/T multipliers.
  ({int power, int toughness}) effectivePtFor(
    TokenGroup group,
    List<TokenGroup> allGroups,
  ) {
    final adj = computePtAdjustment(group, allGroups);
    final rawPower = group.effectivePower + adj.powerDelta;
    final rawToughness = group.effectiveToughness + adj.toughnessDelta;
    return (
      power: rawPower * adj.ptMultiplier,
      toughness: rawToughness * adj.ptMultiplier,
    );
  }

  /// Formatted formula breakdown of the active multipliers (e.g. "2x × 2x × 3x = 12x").
  String get calculationFormula {
    if (useCustomMultiplier) {
      return 'Custom Override: ${effectiveMultiplier}x';
    }
    if (activeCardIds.isEmpty) {
      return '1x (Standard)';
    }

    final activeCards = kKnownEnhancerCards
        .where((c) => activeCardIds.contains(c.id))
        .toList();
    if (activeCards.isEmpty) return '1x';
    if (activeCards.length == 1) {
      return '${activeCards.first.multiplier}x (${activeCards.first.name})';
    }

    final mathTerms = activeCards.map((c) => '${c.multiplier}x').join(' × ');
    return '$mathTerms = ${effectiveMultiplier}x';
  }

  /// Whether any active enhancer doubles +1/+1 counters (e.g. Doubling Season).
  bool get doublesCounters {
    if (useCustomMultiplier) return false;
    return activeCardIds.any((id) {
      final c = kKnownEnhancerCards.where((x) => x.id == id).firstOrNull;
      return c?.doublesCounters ?? false;
    });
  }

  /// Summary badge text (e.g. "2x (Parallel Lives)" or "4x (2 Doublers)").
  String get summaryLabel {
    final mult = effectiveMultiplier;
    if (mult <= 1) return '1x Multiplier';

    if (useCustomMultiplier) {
      return '${mult}x Custom';
    }

    if (activeCardIds.length == 1) {
      final first = kKnownEnhancerCards
          .where((c) => c.id == activeCardIds.first)
          .firstOrNull;
      if (first != null) {
        return '${mult}x (${first.name})';
      }
    }

    return '${mult}x (${activeCardIds.length} Doublers)';
  }

  /// Summary label for active P/T multiplier cards & custom anthem.
  String get ptSummaryLabel {
    final names = kKnownPtMultiplierCards
        .where((c) => activePtCardIds.contains(c.id))
        .map((c) => c.name)
        .toList();
    if (customPowerBonus != 0 || customToughnessBonus != 0) {
      final pStr = customPowerBonus >= 0 ? '+$customPowerBonus' : '$customPowerBonus';
      final tStr =
          customToughnessBonus >= 0 ? '+$customToughnessBonus' : '$customToughnessBonus';
      names.add('Anthem $pStr/$tStr');
    }
    if (names.isEmpty) return 'None';
    if (names.length == 1) return names.first;
    return '${names.length} P/T Buffs';
  }

  Map<String, dynamic> toJson() {
    return {
      'activeCardIds': activeCardIds.toList(),
      'customMultiplier': customMultiplier,
      'useCustomMultiplier': useCustomMultiplier,
      'activePtCardIds': activePtCardIds.toList(),
      'bannerFellowshipCounters': bannerFellowshipCounters,
      if (bannerChosenType != null) 'bannerChosenType': bannerChosenType,
      'sharedAnimosityAttackingOnly': sharedAnimosityAttackingOnly,
      'customPowerBonus': customPowerBonus,
      'customToughnessBonus': customToughnessBonus,
      if (customAnthemType != null) 'customAnthemType': customAnthemType,
    };
  }

  TokenEnhancersState copyWith({
    Set<String>? activeCardIds,
    int? customMultiplier,
    bool? useCustomMultiplier,
    Set<String>? activePtCardIds,
    int? bannerFellowshipCounters,
    String? bannerChosenType,
    bool clearBannerChosenType = false,
    bool? sharedAnimosityAttackingOnly,
    int? customPowerBonus,
    int? customToughnessBonus,
    String? customAnthemType,
    bool clearCustomAnthemType = false,
  }) {
    return TokenEnhancersState(
      activeCardIds: activeCardIds ?? this.activeCardIds,
      customMultiplier: customMultiplier ?? this.customMultiplier,
      useCustomMultiplier: useCustomMultiplier ?? this.useCustomMultiplier,
      activePtCardIds: activePtCardIds ?? this.activePtCardIds,
      bannerFellowshipCounters:
          bannerFellowshipCounters ?? this.bannerFellowshipCounters,
      bannerChosenType: clearBannerChosenType
          ? null
          : (bannerChosenType ?? this.bannerChosenType),
      sharedAnimosityAttackingOnly:
          sharedAnimosityAttackingOnly ?? this.sharedAnimosityAttackingOnly,
      customPowerBonus: customPowerBonus ?? this.customPowerBonus,
      customToughnessBonus: customToughnessBonus ?? this.customToughnessBonus,
      customAnthemType: clearCustomAnthemType
          ? null
          : (customAnthemType ?? this.customAnthemType),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TokenEnhancersState &&
        setEquals(other.activeCardIds, activeCardIds) &&
        other.customMultiplier == customMultiplier &&
        other.useCustomMultiplier == useCustomMultiplier &&
        setEquals(other.activePtCardIds, activePtCardIds) &&
        other.bannerFellowshipCounters == bannerFellowshipCounters &&
        other.bannerChosenType == bannerChosenType &&
        other.sharedAnimosityAttackingOnly == sharedAnimosityAttackingOnly &&
        other.customPowerBonus == customPowerBonus &&
        other.customToughnessBonus == customToughnessBonus &&
        other.customAnthemType == customAnthemType;
  }

  @override
  int get hashCode => Object.hash(
        Object.hashAll(activeCardIds),
        customMultiplier,
        useCustomMultiplier,
        Object.hashAll(activePtCardIds),
        bannerFellowshipCounters,
        bannerChosenType,
        sharedAnimosityAttackingOnly,
        customPowerBonus,
        customToughnessBonus,
        customAnthemType,
      );
}

final tokenEnhancersProvider =
    NotifierProvider<TokenEnhancersNotifier, TokenEnhancersState>(
  TokenEnhancersNotifier.new,
);

class TokenEnhancersNotifier extends Notifier<TokenEnhancersState> {
  bool _userModifiedBeforeHydrate = false;

  @override
  TokenEnhancersState build() {
    _userModifiedBeforeHydrate = false;
    if (ref.watch(appSettingsPersistenceEnabledProvider)) {
      unawaited(_hydrateFromStorage());
    }
    return const TokenEnhancersState();
  }

  Future<void> _hydrateFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kEnhancersPrefsKey);
      if (raw == null || raw.isEmpty) return;
      if (!ref.mounted || _userModifiedBeforeHydrate) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        state = TokenEnhancersState.fromJson(decoded);
      }
    } catch (_) {
      // Ignore storage errors in headless tests.
    }
  }

  Future<void> _persistState(TokenEnhancersState snapshot) async {
    if (!ref.read(appSettingsPersistenceEnabledProvider)) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kEnhancersPrefsKey, jsonEncode(snapshot.toJson()));
    } catch (_) {
      // Ignore storage errors in headless tests.
    }
  }

  void _updateAndPersist(TokenEnhancersState nextState) {
    _userModifiedBeforeHydrate = true;
    state = nextState;
    unawaited(_persistState(nextState));
  }

  void toggleCard(String cardId) {
    final next = Set<String>.from(state.activeCardIds);
    if (next.contains(cardId)) {
      next.remove(cardId);
    } else {
      next.add(cardId);
    }
    _updateAndPersist(
      state.copyWith(
        activeCardIds: next,
        useCustomMultiplier: false,
      ),
    );
  }

  void setCardEnabled(String cardId, bool enabled) {
    final next = Set<String>.from(state.activeCardIds);
    if (enabled) {
      next.add(cardId);
    } else {
      next.remove(cardId);
    }
    _updateAndPersist(
      state.copyWith(
        activeCardIds: next,
        useCustomMultiplier: false,
      ),
    );
  }

  void togglePtCard(
    String cardId, {
    List<TokenGroup> currentGroups = const [],
  }) {
    final next = Set<String>.from(state.activePtCardIds);
    final enabling = !next.contains(cardId);
    if (enabling) {
      next.add(cardId);
    } else {
      next.remove(cardId);
    }

    if (enabling && cardId == 'banner_of_kinship') {
      final creatures = currentGroups.where((g) => g.isCreature).toList();
      if (creatures.isNotEmpty) {
        final chosenType = state.bannerChosenType;
        if (chosenType != null && chosenType.trim().isNotEmpty) {
          final target = canonicalizeTokenNoun(chosenType);
          final matchingCount = creatures
              .where((g) => canonicalizeTokenNoun(g.name) == target)
              .fold<int>(0, (sum, g) => sum + g.count);
          if (matchingCount > 0) {
            _updateAndPersist(
              state.copyWith(
                activePtCardIds: next,
                bannerFellowshipCounters: matchingCount,
              ),
            );
            return;
          }
        } else {
          final countsByType = <String, ({String displayName, int count})>{};
          for (final g in creatures) {
            final key = canonicalizeTokenNoun(g.name);
            final prev = countsByType[key];
            countsByType[key] = (
              displayName: prev?.displayName ?? g.name,
              count: (prev?.count ?? 0) + g.count,
            );
          }
          final top = countsByType.values.reduce(
            (a, b) => a.count >= b.count ? a : b,
          );
          _updateAndPersist(
            state.copyWith(
              activePtCardIds: next,
              bannerChosenType: top.displayName,
              bannerFellowshipCounters: top.count,
            ),
          );
          return;
        }
      }
    }

    _updateAndPersist(state.copyWith(activePtCardIds: next));
  }

  void setPtCardEnabled(
    String cardId,
    bool enabled, {
    List<TokenGroup> currentGroups = const [],
  }) {
    final isCurrentlyEnabled = state.activePtCardIds.contains(cardId);
    if (isCurrentlyEnabled == enabled) return;
    togglePtCard(cardId, currentGroups: currentGroups);
  }

  void setBannerFellowshipCounters(int count) {
    _updateAndPersist(
      state.copyWith(
        bannerFellowshipCounters: count.clamp(0, 9999),
      ),
    );
  }

  void setBannerChosenType(
    String? type, {
    List<TokenGroup> currentGroups = const [],
  }) {
    final trimmed = type?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      final totalCreatures = currentGroups
          .where((g) => g.isCreature)
          .fold<int>(0, (sum, g) => sum + g.count);
      _updateAndPersist(
        state.copyWith(
          clearBannerChosenType: true,
          bannerFellowshipCounters: totalCreatures > 0
              ? totalCreatures
              : state.bannerFellowshipCounters,
        ),
      );
      return;
    }

    final target = canonicalizeTokenNoun(trimmed);
    final matchingCount = currentGroups
        .where((g) => g.isCreature && canonicalizeTokenNoun(g.name) == target)
        .fold<int>(0, (sum, g) => sum + g.count);

    _updateAndPersist(
      state.copyWith(
        bannerChosenType: trimmed,
        bannerFellowshipCounters:
            matchingCount > 0 ? matchingCount : state.bannerFellowshipCounters,
      ),
    );
  }

  void setSharedAnimosityAttackingOnly(bool attackingOnly) {
    _updateAndPersist(
      state.copyWith(sharedAnimosityAttackingOnly: attackingOnly),
    );
  }

  void setCustomAnthemBonus({int? power, int? toughness}) {
    _updateAndPersist(
      state.copyWith(
        customPowerBonus: (power ?? state.customPowerBonus).clamp(-99, 999),
        customToughnessBonus:
            (toughness ?? state.customToughnessBonus).clamp(-99, 999),
      ),
    );
  }

  void setCustomAnthemType(String? type) {
    final trimmed = type?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      _updateAndPersist(state.copyWith(clearCustomAnthemType: true));
    } else {
      _updateAndPersist(state.copyWith(customAnthemType: trimmed));
    }
  }

  void setCustomMultiplier(int mult) {
    _updateAndPersist(
      state.copyWith(
        customMultiplier: mult.clamp(1, 1000000),
        useCustomMultiplier: mult > 1,
        activeCardIds: mult <= 1 ? {} : state.activeCardIds,
      ),
    );
  }

  void reset() {
    _updateAndPersist(const TokenEnhancersState());
  }
}
