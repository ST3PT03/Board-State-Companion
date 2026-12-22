import 'dart:math' as math;

import '../domain/commands/board_command.dart';
import '../domain/models/board_state.dart';
import '../domain/models/card_finish.dart';
import '../domain/models/token_group.dart';

/// Phonetic speech-to-text alias map for MTG token names commonly misheard by
/// device/browser microphones (e.g., "sapraling" / "sapralinks" -> "saproling",
/// "murtholk" / "mur folk" -> "merfolk").
const Map<String, String> kPhoneticTokenAliases = {
  'sapraling': 'saproling',
  'sapralink': 'saproling',
  'saprolink': 'saproling',
  'sapling': 'saproling',
  'saporling': 'saproling',
  'scoot swarm': 'scute swarm',
  'cute swarm': 'scute swarm',
  'topter': 'thopter',
  'fopter': 'thopter',
  'sopter': 'thopter',
  'fary': 'faerie',
  'fairy': 'faerie',
  'meer': 'myr',
  'mer': 'myr',
  'power stone': 'powerstone',
  // Merfolk STT mishearings
  'murtholk': 'merfolk',
  'mertholk': 'merfolk',
  'martholk': 'merfolk',
  'mur tholk': 'merfolk',
  'mer tholk': 'merfolk',
  'mur folk': 'merfolk',
  'mer folk': 'merfolk',
  'murfolk': 'merfolk',
  'mirfolk': 'merfolk',
  'morfolk': 'merfolk',
  'murfalk': 'merfolk',
  'merfalk': 'merfolk',
  'marfolk': 'merfolk',
  'mar folk': 'merfolk',
  'morefolk': 'merfolk',
  'more folk': 'merfolk',
  'myrfolk': 'merfolk',
  'myr folk': 'merfolk',
  'merpholk': 'merfolk',
  'murpholk': 'merfolk',
  'mirtholk': 'merfolk',
  'mirth folk': 'merfolk',
  'murfoke': 'merfolk',
  'merfoke': 'merfolk',
  'murthoke': 'merfolk',
  'merthoke': 'merfolk',
  'mirthoke': 'merfolk',
  'murphoke': 'merfolk',
  'merphoke': 'merfolk',
  'murth oak': 'merfolk',
  'murph oak': 'merfolk',
  'merth oak': 'merfolk',
  'merph oak': 'merfolk',
  'mirth oak': 'merfolk',
  'more oak': 'merfolk',
  'mer falk': 'merfolk',
  'mur falk': 'merfolk',
  'merfulk': 'merfolk',
  'murfulk': 'merfolk',
  'merfok': 'merfolk',
  'murfok': 'merfolk',
  'murlok': 'merfolk',
  'murloc': 'merfolk',
  'murlock': 'merfolk',
  'merlock': 'merfolk',
  'marlock': 'merfolk',
  'norfolk': 'merfolk',
  'north folk': 'merfolk',
  // Other common Commander token STT mishearings
  'tree folk': 'treefolk',
  'three folk': 'treefolk',
  'el drazi': 'eldrazi',
  'eldrazy': 'eldrazi',
  'eldrazzi': 'eldrazi',
  'fyrexian': 'phyrexian',
  'phirexian': 'phyrexian',
  'fire exian': 'phyrexian',
  'shape shifter': 'shapeshifter',
  'cobold': 'kobold',
  'kith kin': 'kithkin',
  'sliffer': 'sliver',
  'pegasis': 'pegasus',
  // Marit Lage STT mishearings
  'maarit lage': 'marit lage',
  'merit lage': 'marit lage',
  'merrit lage': 'marit lage',
  'marit large': 'marit lage',
  'merit large': 'marit lage',
  'marit lodge': 'marit lage',
  'merit lodge': 'marit lage',
  'marit lague': 'marit lage',
  'marret lage': 'marit lage',
  'married lage': 'marit lage',
  'marit': 'marit lage',
  'maarit': 'marit lage',
  'merit': 'marit lage',
};

/// Maximum number of tokens in a single stack (matching Stack Management limits)
/// so extreme multipliers or custom inputs can never cause 64-bit integer overflow.
const int kMaxTokenStackCount = 999999;

/// Pure, deterministic reducer that applies a [BoardCommand] to [BoardState].
BoardState applyBoardCommand(
  BoardState state,
  BoardCommand command, {
  required String Function() generateId,
}) {
  return switch (command) {
    CreateTokensCommand() => _applyCreateTokens(state, command, generateId),
    RemoveTokensCommand() => _applyRemoveTokens(state, command),
    SetTappedCommand() => _applySetTapped(state, command, generateId),
    UntapAllCommand() => _applyUntapAll(state),
    ModifyCountersCommand() => _applyModifyCounters(state, command, generateId),
    ClearBoardCommand() => state.copyWith(tokenGroups: const []),
    UpdateTokenGroupCommand() =>
        _applyUpdateTokenGroup(state, command, generateId),
  };
}

BoardState _applyCreateTokens(
  BoardState state,
  CreateTokensCommand command,
  String Function() generateId,
) {
  final trimmedName = command.name.trim();
  if (trimmedName.isEmpty || command.count <= 0) return state;

  final clampedCount = command.count.clamp(1, kMaxTokenStackCount);
  final hasHaste = command.keywords.any(
    (k) => k.trim().toLowerCase() == 'haste',
  );
  final created = TokenGroup(
    id: generateId(),
    name: trimmedName,
    isCreature: command.isCreature,
    basePower: command.basePower,
    baseToughness: command.baseToughness,
    colors: command.colors,
    keywords: command.keywords,
    count: clampedCount,
    plusOneCounters: command.plusOneCounters,
    isTapped: command.isTapped,
    hasSummoningSickness:
        command.isCreature ? (command.hasSummoningSickness ?? !hasHaste) : false,
  );

  final updatedGroups = _consolidateGroups([...state.tokenGroups, created]);
  return state.copyWith(tokenGroups: updatedGroups);
}

BoardState _applySetTapped(
  BoardState state,
  SetTappedCommand command,
  String Function() generateId,
) {
  // 1. Tap/untap all creatures (e.g., "tap all creatures" / long-press untap):
  if (command.allCreatures) {
    final nextGroups = state.tokenGroups.map((g) {
      if (!g.isCreature) return g;
      if (command.isTapped) {
        return g.isTapped ? g : g.copyWith(isTapped: true);
      }
      if (!g.isTapped && !g.hasSummoningSickness) return g;
      return g.copyWith(isTapped: false, hasSummoningSickness: false);
    }).toList();
    return state.copyWith(tokenGroups: _consolidateGroups(nextGroups));
  }

  // 2. Tap/untap by groupId (Touch UI / Omni-Puck):
  if (command.groupId != null) {
    final index = state.tokenGroups.indexWhere((g) => g.id == command.groupId);
    if (index == -1) return state;
    return _tapGroupSlice(
      state: state,
      index: index,
      isTapped: command.isTapped,
      requestedCount: command.count,
      generateId: generateId,
    );
  }

  // 3. Tap/untap by spoken tokenName (e.g., "tap all Zombies" or "tap 3 Goblins"):
  final rawName = command.tokenName?.trim();
  if (rawName == null || rawName.isEmpty) return state;

  final matchingIndices = _findMatchingGroupIndices(state.tokenGroups, rawName)
      .where((idx) => state.tokenGroups[idx].isTapped != command.isTapped)
      .toList();
  if (matchingIndices.isEmpty) return state;

  if (command.count == null) {
    final matchSet = matchingIndices.toSet();
    final nextGroups = [
      for (var i = 0; i < state.tokenGroups.length; i++)
        matchSet.contains(i)
            ? state.tokenGroups[i].copyWith(isTapped: command.isTapped)
            : state.tokenGroups[i],
    ];
    return state.copyWith(tokenGroups: _consolidateGroups(nextGroups));
  }

  var remaining = command.count!;
  var working = state;
  for (final idx in matchingIndices) {
    if (remaining <= 0) break;
    final group = working.findById(state.tokenGroups[idx].id);
    if (group == null || group.isTapped == command.isTapped) continue;
    final currentIdx =
        working.tokenGroups.indexWhere((g) => g.id == group.id);
    if (currentIdx == -1) continue;
    final slice = remaining >= group.count ? group.count : remaining;
    working = _tapGroupSlice(
      state: working,
      index: currentIdx,
      isTapped: command.isTapped,
      requestedCount: slice,
      generateId: generateId,
    );
    remaining -= slice;
  }
  return working;
}

BoardState _tapGroupSlice({
  required BoardState state,
  required int index,
  required bool isTapped,
  required int? requestedCount,
  required String Function() generateId,
}) {
  final target = state.tokenGroups[index];
  if (target.isTapped == isTapped) return state;

  final moveCount = (requestedCount == null || requestedCount >= target.count)
      ? target.count
      : requestedCount;

  final nextGroups = List<TokenGroup>.of(state.tokenGroups);
  if (moveCount >= target.count) {
    nextGroups[index] = target.copyWith(isTapped: isTapped);
  } else {
    nextGroups[index] = target.copyWith(count: target.count - moveCount);
    nextGroups.insert(
      index + 1,
      target.copyWith(
        id: generateId(),
        count: moveCount,
        isTapped: isTapped,
        clearAssignedPuckId: true,
      ),
    );
  }
  return state.copyWith(tokenGroups: _consolidateGroups(nextGroups));
}

BoardState _applyUntapAll(BoardState state) {
  if (state.tokenGroups.every((g) => !g.isTapped && !g.hasSummoningSickness)) {
    return state;
  }

  final untapped = state.tokenGroups
      .map((g) => (g.isTapped || g.hasSummoningSickness)
          ? g.copyWith(isTapped: false, hasSummoningSickness: false)
          : g)
      .toList();

  return state.copyWith(tokenGroups: _consolidateGroups(untapped));
}

BoardState _applyModifyCounters(
  BoardState state,
  ModifyCountersCommand command,
  String Function() generateId,
) {
  if (command.delta == 0) return state;

  // 1. Buff/debuff all creatures (e.g. "put a +1/+1 counter on all creatures"):
  if (command.allCreatures) {
    final nextGroups = state.tokenGroups.map((g) {
      if (!g.isCreature) return g;
      return g.copyWith(plusOneCounters: g.plusOneCounters + command.delta);
    }).toList();
    return state.copyWith(tokenGroups: _consolidateGroups(nextGroups));
  }

  // 2. Buff/debuff by groupId (Touch UI / Omni-Puck):
  if (command.groupId != null) {
    final index = state.tokenGroups.indexWhere((g) => g.id == command.groupId);
    if (index == -1) return state;
    return _modifyGroupCountersSlice(
      state: state,
      index: index,
      delta: command.delta,
      requestedCount: command.count,
      generateId: generateId,
    );
  }

  // 3. Buff/debuff by spoken tokenName (e.g. "add 3 +1/+1 counters to Saprolings"):
  final rawName = command.tokenName?.trim();
  if (rawName == null || rawName.isEmpty) return state;

  final matchingIndices = _findMatchingGroupIndices(state.tokenGroups, rawName);
  if (matchingIndices.isEmpty) return state;

  if (command.count == null) {
    final matchSet = matchingIndices.toSet();
    final nextGroups = [
      for (var i = 0; i < state.tokenGroups.length; i++)
        matchSet.contains(i)
            ? state.tokenGroups[i].copyWith(
                plusOneCounters:
                    state.tokenGroups[i].plusOneCounters + command.delta,
              )
            : state.tokenGroups[i],
    ];
    return state.copyWith(tokenGroups: _consolidateGroups(nextGroups));
  }

  // Apply to [command.count] individual tokens matching [rawName]:
  var remaining = command.count!;
  var working = state;
  for (final idx in matchingIndices) {
    if (remaining <= 0) break;
    final originalId = state.tokenGroups[idx].id;
    final currentIdx =
        working.tokenGroups.indexWhere((g) => g.id == originalId);
    if (currentIdx == -1) continue;
    final group = working.tokenGroups[currentIdx];
    final slice = remaining >= group.count ? group.count : remaining;
    working = _modifyGroupCountersSlice(
      state: working,
      index: currentIdx,
      delta: command.delta,
      requestedCount: slice,
      generateId: generateId,
    );
    remaining -= slice;
  }
  return working;
}

BoardState _modifyGroupCountersSlice({
  required BoardState state,
  required int index,
  required int delta,
  required int? requestedCount,
  required String Function() generateId,
}) {
  final target = state.tokenGroups[index];
  final moveCount = (requestedCount == null || requestedCount >= target.count)
      ? target.count
      : requestedCount;
  final updatedCounters = target.plusOneCounters + delta;

  final nextGroups = List<TokenGroup>.of(state.tokenGroups);
  if (moveCount >= target.count) {
    nextGroups[index] = target.copyWith(plusOneCounters: updatedCounters);
  } else {
    nextGroups[index] = target.copyWith(count: target.count - moveCount);
    nextGroups.insert(
      index + 1,
      target.copyWith(
        id: generateId(),
        count: moveCount,
        plusOneCounters: updatedCounters,
        clearAssignedPuckId: true,
      ),
    );
  }

  return state.copyWith(tokenGroups: _consolidateGroups(nextGroups));
}

BoardState _applyRemoveTokens(BoardState state, RemoveTokensCommand command) {
  if (command.groupId != null) {
    final index = state.tokenGroups.indexWhere((g) => g.id == command.groupId);
    if (index == -1) return state;

    final target = state.tokenGroups[index];
    final nextGroups = List<TokenGroup>.of(state.tokenGroups);
    final removeCount = command.count;

    if (removeCount == null || removeCount >= target.count) {
      nextGroups.removeAt(index);
    } else {
      nextGroups[index] = target.copyWith(count: target.count - removeCount);
    }

    return state.copyWith(tokenGroups: _consolidateGroups(nextGroups));
  }

  final rawName = command.tokenName?.trim();
  if (rawName == null || rawName.isEmpty) return state;

  final matchingIndices = _findMatchingGroupIndices(state.tokenGroups, rawName);
  if (matchingIndices.isEmpty) return state;

  if (command.count == null) {
    final matchSet = matchingIndices.toSet();
    final remaining = [
      for (var i = 0; i < state.tokenGroups.length; i++)
        if (!matchSet.contains(i)) state.tokenGroups[i],
    ];
    return state.copyWith(tokenGroups: remaining);
  }

  matchingIndices.sort((a, b) {
    final ga = state.tokenGroups[a];
    final gb = state.tokenGroups[b];
    if (ga.isTapped != gb.isTapped) {
      return ga.isTapped ? -1 : 1;
    }
    return ga.plusOneCounters.compareTo(gb.plusOneCounters);
  });

  var remainingToRemove = command.count!;
  final updatedCounts = <int, int>{
    for (var i = 0; i < state.tokenGroups.length; i++)
      i: state.tokenGroups[i].count,
  };

  for (final idx in matchingIndices) {
    if (remainingToRemove <= 0) break;
    final available = updatedCounts[idx]!;
    final taken =
        remainingToRemove >= available ? available : remainingToRemove;
    updatedCounts[idx] = available - taken;
    remainingToRemove -= taken;
  }

  final nextGroups = <TokenGroup>[];
  for (var i = 0; i < state.tokenGroups.length; i++) {
    final newCount = updatedCounts[i]!;
    if (newCount > 0) {
      final group = state.tokenGroups[i];
      nextGroups.add(
        newCount == group.count ? group : group.copyWith(count: newCount),
      );
    }
  }

  return state.copyWith(tokenGroups: _consolidateGroups(nextGroups));
}

/// Merges compatible stacks, removes empty stacks, and enforces MTG rule 704.5f
/// (creatures with effective toughness <= 0 cease to exist).
List<TokenGroup> _consolidateGroups(List<TokenGroup> groups) {
  final consolidated = <TokenGroup>[];

  for (final candidate in groups) {
    if (candidate.count <= 0) continue;
    if (candidate.isCreature && candidate.effectiveToughness <= 0) continue;

    final matchIndex =
        consolidated.indexWhere((existing) => existing.canMergeWith(candidate));
    if (matchIndex == -1) {
      consolidated.add(
        candidate.count > kMaxTokenStackCount
            ? candidate.copyWith(count: kMaxTokenStackCount)
            : candidate,
      );
    } else {
      final existing = consolidated[matchIndex];
      final preferCandidateIdentity =
          existing.assignedPuckId == null && candidate.assignedPuckId != null;
      final mergedCount = existing.count >= kMaxTokenStackCount - candidate.count
          ? kMaxTokenStackCount
          : existing.count + candidate.count;

      consolidated[matchIndex] = existing.copyWith(
        id: preferCandidateIdentity ? candidate.id : existing.id,
        count: mergedCount,
        abilityText: existing.abilityText ?? candidate.abilityText,
        artImageUrl: existing.artImageUrl ?? candidate.artImageUrl,
        assignedPuckId: existing.assignedPuckId ?? candidate.assignedPuckId,
      );
    }
  }

  return consolidated;
}

/// Finds indices in [groups] matching [queryName], first by canonical/phonetic
/// name match and falling back to fuzzy edit-distance (`<= 2` for names >= 5 chars)
/// so STT mishearings like "sapralinks" still hit an active "Saproling" stack!
List<int> _findMatchingGroupIndices(
  List<TokenGroup> groups,
  String queryName,
) {
  final exact = <int>[];
  final canonicalQuery = canonicalizeTokenNoun(queryName);

  for (var i = 0; i < groups.length; i++) {
    if (canonicalizeTokenNoun(groups[i].name) == canonicalQuery) {
      exact.add(i);
    }
  }
  if (exact.isNotEmpty) return exact;

  // Fuzzy fallback against existing board tokens for longer names:
  if (canonicalQuery.length < 5) return const [];

  var bestDistance = 3; // Max allowed distance = 2
  final fuzzy = <int>[];
  for (var i = 0; i < groups.length; i++) {
    final target = canonicalizeTokenNoun(groups[i].name);
    if (target.length < 4) continue;
    final dist = _levenshtein(canonicalQuery, target);
    if (dist < bestDistance) {
      bestDistance = dist;
      fuzzy
        ..clear()
        ..add(i);
    } else if (dist == bestDistance) {
      fuzzy.add(i);
    }
  }
  return bestDistance <= 2 ? fuzzy : const [];
}

/// Singularizes and resolves known phonetic STT aliases.
String canonicalizeTokenNoun(String raw) {
  var normalized = raw.trim().toLowerCase();
  if (normalized.endsWith(' token')) {
    normalized = normalized.substring(0, normalized.length - 6).trim();
  } else if (normalized.endsWith(' tokens')) {
    normalized = normalized.substring(0, normalized.length - 7).trim();
  }

  normalized = _singularize(normalized);
  return kPhoneticTokenAliases[normalized] ?? normalized;
}

/// Resolves [raw] against [knownCanonicalKeys] using exact alias lookup first,
/// then phonetic skeleton matching (handling STT splits like "mur folk" and
/// consonant/vowel substitutions like "murtholk" -> "merfolk").
String resolvePhoneticTokenNoun(
  String raw,
  Iterable<String> knownCanonicalKeys,
) {
  final canonical = canonicalizeTokenNoun(raw);
  if (canonical.isEmpty) return canonical;

  final knownSet = knownCanonicalKeys.toSet();
  if (knownSet.contains(canonical)) return canonical;

  // Try space-collapsed exact match (e.g. "mur folk" -> "murfolk" -> "merfolk"):
  final collapsed = canonical.replaceAll(' ', '');
  if (kPhoneticTokenAliases.containsKey(collapsed)) {
    return kPhoneticTokenAliases[collapsed]!;
  }
  if (knownSet.contains(collapsed)) return collapsed;

  if (collapsed.length < 4) return canonical;

  final inputSkeleton = _phoneticSkeleton(collapsed);
  if (inputSkeleton.length < 4) return canonical;

  // 1. Exact phonetic skeleton match against known canonical keys:
  for (final key in knownSet) {
    final keyCollapsed = key.replaceAll(' ', '');
    if (keyCollapsed.length < 4) continue;
    if (_phoneticSkeleton(keyCollapsed) == inputSkeleton) {
      return key;
    }
  }

  // 2. Bounded edit distance <= 1 on phonetic skeleton for longer names (>= 6 chars):
  if (inputSkeleton.length >= 6) {
    String? bestMatch;
    var bestDist = 2;
    for (final key in knownSet) {
      final keySkeleton = _phoneticSkeleton(key.replaceAll(' ', ''));
      if ((keySkeleton.length - inputSkeleton.length).abs() > 1) continue;
      final dist = _levenshtein(inputSkeleton, keySkeleton);
      if (dist < bestDist) {
        bestDist = dist;
        bestMatch = key;
      }
    }
    if (bestMatch != null) return bestMatch;
  }

  return canonical;
}

String _phoneticSkeleton(String word) {
  var s = word
      .toLowerCase()
      .replaceAll('ph', 'f')
      .replaceAll('th', 'f')
      .replaceAll('ck', 'k')
      .replaceAll('qu', 'kw')
      .replaceAll('ur', 'er')
      .replaceAll('ir', 'er')
      .replaceAll(RegExp(r'(?:olk|alk|ulk|oak|oke|ock)'), 'ok')
      .replaceAll('ae', 'a')
      .replaceAll('ai', 'a')
      .replaceAll('ay', 'a')
      .replaceAll('ee', 'e')
      .replaceAll('ea', 'e')
      .replaceAll('oo', 'u')
      .replaceAll('ou', 'u')
      .replaceAll('z', 's')
      .replaceAll('y', 'i');

  // Collapse consecutive duplicate characters (e.g. "ll" -> "l", "ss" -> "s").
  final buf = StringBuffer();
  String? prev;
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    if (ch != prev) {
      buf.write(ch);
      prev = ch;
    }
  }
  return buf.toString();
}

String _singularize(String normalized) {
  if (normalized.endsWith('ves') && normalized.length > 4) {
    return '${normalized.substring(0, normalized.length - 3)}f';
  }
  if (normalized.endsWith('ies') && normalized.length > 4) {
    final stem = normalized.substring(0, normalized.length - 3);
    if (stem == 'faer' || stem == 'zomb') return '${stem}ie';
    return '${stem}y';
  }
  if (normalized.endsWith('es') &&
      (normalized.endsWith('ches') ||
          normalized.endsWith('shes') ||
          normalized.endsWith('xes') ||
          normalized.endsWith('sses'))) {
    return normalized.substring(0, normalized.length - 2);
  }
  if (normalized.endsWith('s') &&
      !normalized.endsWith('ss') &&
      normalized.length > 2) {
    return normalized.substring(0, normalized.length - 1);
  }
  return normalized;
}

int _levenshtein(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;

  final prev = List<int>.generate(b.length + 1, (i) => i);
  final curr = List<int>.filled(b.length + 1, 0);

  for (var i = 0; i < a.length; i++) {
    curr[0] = i + 1;
    for (var j = 0; j < b.length; j++) {
      final cost = a.codeUnitAt(i) == b.codeUnitAt(j) ? 0 : 1;
      curr[j + 1] = math.min(
        math.min(curr[j] + 1, prev[j + 1] + 1),
        prev[j] + cost,
      );
    }
    for (var j = 0; j <= b.length; j++) {
      prev[j] = curr[j];
    }
  }
  return prev[b.length];
}

BoardState _applyUpdateTokenGroup(
  BoardState state,
  UpdateTokenGroupCommand command,
  String Function() generateId,
) {
  // 1. By specific groupId (Touch UI / sheet):
  if (command.groupId != null) {
    final index = state.tokenGroups.indexWhere((g) => g.id == command.groupId);
    if (index == -1) return state;
    return _applyUpdateGroupSlice(
      state: state,
      index: index,
      count: command.count,
      keywordsToAdd: command.keywordsToAdd,
      keywordsToRemove: command.keywordsToRemove,
      setKeywords: command.setKeywords,
      finish: command.finish,
      clearFinish: command.clearFinish,
      hasSummoningSickness: command.hasSummoningSickness,
      generateId: generateId,
    );
  }

  // 2. All creatures (e.g. "give all creatures Trample"):
  if (command.allCreatures) {
    if (state.tokenGroups.isEmpty) return state;
    final nextGroups = state.tokenGroups.map((g) {
      if (!g.isCreature) return g;
      final kwSet = g.keywords.toSet()
        ..addAll(command.keywordsToAdd)
        ..removeAll(command.keywordsToRemove);
      final nextKeywords = kwSet.toList();
      final nextHasHaste =
          nextKeywords.any((k) => k.trim().toLowerCase() == 'haste');
      final nextSick = command.hasSummoningSickness ??
          (nextHasHaste ? false : g.hasSummoningSickness);
      return g.copyWith(
        keywords: nextKeywords,
        hasSummoningSickness: nextSick,
      );
    }).toList();
    return state.copyWith(tokenGroups: _consolidateGroups(nextGroups));
  }

  // 3. By spoken tokenName (e.g. "give all Goblins Flying", "give 2 Soldiers Lifelink"):
  final rawName = command.tokenName?.trim();
  if (rawName == null || rawName.isEmpty) return state;

  final matchingIndices = _findMatchingGroupIndices(state.tokenGroups, rawName);
  if (matchingIndices.isEmpty) return state;

  if (command.count == null) {
    final matchSet = matchingIndices.toSet();
    final nextGroups = [
      for (var i = 0; i < state.tokenGroups.length; i++)
        if (matchSet.contains(i))
          () {
            final g = state.tokenGroups[i];
            final nextKeywords = (g.keywords.toSet()
                  ..addAll(command.keywordsToAdd)
                  ..removeAll(command.keywordsToRemove))
                .toList();
            final nextHasHaste =
                nextKeywords.any((k) => k.trim().toLowerCase() == 'haste');
            final nextSick = g.isCreature
                ? (command.hasSummoningSickness ??
                    (nextHasHaste ? false : g.hasSummoningSickness))
                : false;
            return g.copyWith(
              keywords: nextKeywords,
              hasSummoningSickness: nextSick,
            );
          }()
        else
          state.tokenGroups[i],
    ];
    return state.copyWith(tokenGroups: _consolidateGroups(nextGroups));
  }

  var remaining = command.count!;
  var working = state;
  for (final idx in matchingIndices) {
    if (remaining <= 0) break;
    final group = working.findById(state.tokenGroups[idx].id);
    if (group == null) continue;
    final currentIdx = working.tokenGroups.indexWhere((g) => g.id == group.id);
    if (currentIdx == -1) continue;
    final slice = remaining >= group.count ? group.count : remaining;
    working = _applyUpdateGroupSlice(
      state: working,
      index: currentIdx,
      count: slice,
      keywordsToAdd: command.keywordsToAdd,
      keywordsToRemove: command.keywordsToRemove,
      setKeywords: command.setKeywords,
      finish: command.finish,
      clearFinish: command.clearFinish,
      hasSummoningSickness: command.hasSummoningSickness,
      generateId: generateId,
    );
    remaining -= slice;
  }
  return working;
}

BoardState _applyUpdateGroupSlice({
  required BoardState state,
  required int index,
  required int? count,
  required List<String> keywordsToAdd,
  required List<String> keywordsToRemove,
  required List<String>? setKeywords,
  required CardFinish? finish,
  required bool clearFinish,
  required bool? hasSummoningSickness,
  required String Function() generateId,
}) {
  final group = state.tokenGroups[index];
  final applyCount = count ?? group.count;
  if (applyCount <= 0) return state;

  final List<String> nextKeywords;
  if (setKeywords != null) {
    nextKeywords = List<String>.from(setKeywords);
  } else {
    final kwSet = group.keywords.toSet()
      ..addAll(keywordsToAdd)
      ..removeAll(keywordsToRemove);
    nextKeywords = kwSet.toList();
  }

  final nextFinish = clearFinish ? null : (finish ?? group.finish);
  final nextHasHaste =
      nextKeywords.any((k) => k.trim().toLowerCase() == 'haste');
  final nextSick = group.isCreature
      ? (hasSummoningSickness ??
          (nextHasHaste ? false : group.hasSummoningSickness))
      : false;

  if (applyCount >= group.count) {
    final updated = group.copyWith(
      keywords: nextKeywords,
      finish: nextFinish,
      clearFinish: clearFinish,
      hasSummoningSickness: nextSick,
    );
    final nextGroups = List<TokenGroup>.of(state.tokenGroups)..[index] = updated;
    return state.copyWith(tokenGroups: _consolidateGroups(nextGroups));
  }

  final remaining = group.copyWith(count: group.count - applyCount);
  final split = group.copyWith(
    id: generateId(),
    count: applyCount,
    keywords: nextKeywords,
    finish: nextFinish,
    clearFinish: clearFinish,
    hasSummoningSickness: nextSick,
  );

  final nextGroups = <TokenGroup>[];
  for (var i = 0; i < state.tokenGroups.length; i++) {
    if (i == index) {
      nextGroups.add(remaining);
      nextGroups.add(split);
    } else {
      nextGroups.add(state.tokenGroups[i]);
    }
  }

  return state.copyWith(tokenGroups: _consolidateGroups(nextGroups));
}
