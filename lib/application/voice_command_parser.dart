import '../domain/commands/board_command.dart';
import '../domain/models/token_group.dart';
import 'board_reducer.dart' show resolvePhoneticTokenNoun;
import 'token_enhancers_notifier.dart'
    show kKnownEnhancerCards, kKnownPtMultiplierCards;

class _TokenPreset {
  const _TokenPreset({
    required this.canonicalName,
    this.isCreature = true,
    this.basePower = 1,
    this.baseToughness = 1,
    this.colors = const [MtgColor.colorless],
    this.defaultKeywords = const [],
  });

  final String canonicalName;
  final bool isCreature;
  final int basePower;
  final int baseToughness;
  final List<MtgColor> colors;
  final List<String> defaultKeywords;
}

const Map<String, _TokenPreset> _knownTokenPresets = {
  // Non-creature tokens
  'treasure': _TokenPreset(canonicalName: 'Treasure', isCreature: false),
  'clue': _TokenPreset(canonicalName: 'Clue', isCreature: false),
  'food': _TokenPreset(canonicalName: 'Food', isCreature: false),
  'blood': _TokenPreset(canonicalName: 'Blood', isCreature: false),
  'map': _TokenPreset(canonicalName: 'Map', isCreature: false),
  'powerstone': _TokenPreset(canonicalName: 'Powerstone', isCreature: false),
  'gold': _TokenPreset(canonicalName: 'Gold', isCreature: false),
  'junk': _TokenPreset(canonicalName: 'Junk', isCreature: false),
  'shard': _TokenPreset(canonicalName: 'Shard', isCreature: false),

  // Common Commander creature tokens
  'soldier': _TokenPreset(canonicalName: 'Soldier', colors: [MtgColor.white]),
  'spirit': _TokenPreset(canonicalName: 'Spirit', colors: [MtgColor.white]),
  'human': _TokenPreset(canonicalName: 'Human', colors: [MtgColor.white]),
  'knight': _TokenPreset(
    canonicalName: 'Knight',
    basePower: 2,
    baseToughness: 2,
    colors: [MtgColor.white],
  ),
  'angel': _TokenPreset(
    canonicalName: 'Angel',
    basePower: 4,
    baseToughness: 4,
    colors: [MtgColor.white],
  ),
  'bird': _TokenPreset(canonicalName: 'Bird', colors: [MtgColor.white]),
  'cat': _TokenPreset(canonicalName: 'Cat', colors: [MtgColor.white]),
  'merfolk': _TokenPreset(canonicalName: 'Merfolk', colors: [MtgColor.blue]),
  'faerie': _TokenPreset(canonicalName: 'Faerie', colors: [MtgColor.blue]),
  'illusion': _TokenPreset(canonicalName: 'Illusion', colors: [MtgColor.blue]),
  'kraken': _TokenPreset(
    canonicalName: 'Kraken',
    basePower: 9,
    baseToughness: 9,
    colors: [MtgColor.blue],
  ),
  'sphinx': _TokenPreset(
    canonicalName: 'Sphinx',
    basePower: 4,
    baseToughness: 4,
    colors: [MtgColor.blue],
  ),
  'drake': _TokenPreset(
    canonicalName: 'Drake',
    basePower: 2,
    baseToughness: 2,
    colors: [MtgColor.blue],
  ),
  'thopter': _TokenPreset(canonicalName: 'Thopter'),
  'myr': _TokenPreset(canonicalName: 'Myr'),
  'servo': _TokenPreset(canonicalName: 'Servo'),
  'construct': _TokenPreset(canonicalName: 'Construct'),
  'eldrazi': _TokenPreset(canonicalName: 'Eldrazi'),
  'eldrazi spawn': _TokenPreset(
    canonicalName: 'Eldrazi Spawn',
    basePower: 0,
    baseToughness: 1,
  ),
  'eldrazi scion': _TokenPreset(canonicalName: 'Eldrazi Scion'),
  'sliver': _TokenPreset(canonicalName: 'Sliver'),
  'shapeshifter': _TokenPreset(canonicalName: 'Shapeshifter'),
  'zombie': _TokenPreset(
    canonicalName: 'Zombie',
    basePower: 2,
    baseToughness: 2,
    colors: [MtgColor.black],
  ),
  'rat': _TokenPreset(canonicalName: 'Rat', colors: [MtgColor.black]),
  'vampire': _TokenPreset(canonicalName: 'Vampire', colors: [MtgColor.black]),
  'pirate': _TokenPreset(canonicalName: 'Pirate', colors: [MtgColor.black]),
  'phyrexian': _TokenPreset(
    canonicalName: 'Phyrexian',
    colors: [MtgColor.black],
  ),
  'skeleton': _TokenPreset(canonicalName: 'Skeleton', colors: [MtgColor.black]),
  'horror': _TokenPreset(canonicalName: 'Horror', colors: [MtgColor.black]),
  'demon': _TokenPreset(
    canonicalName: 'Demon',
    basePower: 5,
    baseToughness: 5,
    colors: [MtgColor.black],
  ),
  'marit lage': _TokenPreset(
    canonicalName: 'Marit Lage',
    basePower: 20,
    baseToughness: 20,
    colors: [MtgColor.black],
    defaultKeywords: ['Flying', 'Indestructible'],
  ),
  'goblin': _TokenPreset(canonicalName: 'Goblin', colors: [MtgColor.red]),
  'kobold': _TokenPreset(
    canonicalName: 'Kobold',
    basePower: 0,
    baseToughness: 1,
    colors: [MtgColor.red],
  ),
  'dragon': _TokenPreset(
    canonicalName: 'Dragon',
    basePower: 4,
    baseToughness: 4,
    colors: [MtgColor.red],
  ),
  'devil': _TokenPreset(canonicalName: 'Devil', colors: [MtgColor.red]),
  'elemental': _TokenPreset(
    canonicalName: 'Elemental',
    basePower: 3,
    baseToughness: 1,
    colors: [MtgColor.red],
  ),
  'saproling': _TokenPreset(
    canonicalName: 'Saproling',
    colors: [MtgColor.green],
  ),
  'elf': _TokenPreset(canonicalName: 'Elf', colors: [MtgColor.green]),
  'elf warrior': _TokenPreset(
    canonicalName: 'Elf Warrior',
    colors: [MtgColor.green],
  ),
  'treefolk': _TokenPreset(
    canonicalName: 'Treefolk',
    basePower: 2,
    baseToughness: 5,
    colors: [MtgColor.green],
  ),
  'bear': _TokenPreset(
    canonicalName: 'Bear',
    basePower: 2,
    baseToughness: 2,
    colors: [MtgColor.green],
  ),
  'squirrel': _TokenPreset(canonicalName: 'Squirrel', colors: [MtgColor.green]),
  'insect': _TokenPreset(canonicalName: 'Insect', colors: [MtgColor.green]),
  'snake': _TokenPreset(canonicalName: 'Snake', colors: [MtgColor.green]),
  'spider': _TokenPreset(
    canonicalName: 'Spider',
    basePower: 1,
    baseToughness: 2,
    colors: [MtgColor.green],
  ),
  'ooze': _TokenPreset(canonicalName: 'Ooze', colors: [MtgColor.green]),
  'scute swarm': _TokenPreset(
    canonicalName: 'Scute Swarm',
    colors: [MtgColor.green],
  ),
  'wolf': _TokenPreset(
    canonicalName: 'Wolf',
    basePower: 2,
    baseToughness: 2,
    colors: [MtgColor.green],
  ),
  'beast': _TokenPreset(
    canonicalName: 'Beast',
    basePower: 3,
    baseToughness: 3,
    colors: [MtgColor.green],
  ),
  'plant': _TokenPreset(
    canonicalName: 'Plant',
    basePower: 0,
    baseToughness: 1,
    colors: [MtgColor.green],
  ),
  'pest': _TokenPreset(
    canonicalName: 'Pest',
    colors: [MtgColor.black, MtgColor.green],
  ),
  'inkling': _TokenPreset(
    canonicalName: 'Inkling',
    basePower: 2,
    baseToughness: 1,
    colors: [MtgColor.white, MtgColor.black],
  ),
};

const List<String> kMtgVoiceContextualPhrases = [
  '1/1',
  '2/2',
  '3/3',
  '4/4',
  '0/1',
  '+1/+1',
  '-1/-1',
  'Goblin',
  'Goblins',
  'Soldier',
  'Soldiers',
  'Saproling',
  'Saprolings',
  'Merfolk',
  'Zombie',
  'Zombies',
  'Treasure',
  'Treasures',
  'Clue',
  'Food',
  'Eldrazi',
  'Eldrazi Spawn',
  'Eldrazi Scion',
  'Thopter',
  'Myr',
  'Servo',
  'Construct',
  'Phyrexian',
  'Scute Swarm',
  'Angel',
  'Spirit',
  'Elf Warrior',
  'Squirrel',
  'Vampire',
  'Dragon',
  'Knight',
  'Treefolk',
  'Marit Lage',
  'Flying',
  'Haste',
  'Vigilance',
  'Lifelink',
  'Deathtouch',
  'Trample',
  'Hexproof',
  'Menace',
  'Indestructible',
  'First Strike',
  'Double Strike',
  'Reach',
  'Defender',
  'Ward',
  'Parallel Lives',
  'Doubling Season',
  'Mondrak',
  'Banner of Kinship',
  'Ojer Taq',
  'untap all',
  'board wipe',
];

bool isKnownTokenPresetName(String displayName) {
  final lower = displayName.trim().toLowerCase();
  if (lower.isEmpty) return false;
  return _knownTokenPresets.values.any(
    (preset) => preset.canonicalName.toLowerCase() == lower,
  );
}

const Set<(int, int)> _asymmetricSpokenPts = {
  (0, 1),
  (1, 2),
  (2, 1),
  (3, 1),
  (1, 3),
  (2, 3),
  (3, 2),
  (2, 4),
  (4, 2),
  (2, 5),
};

bool _isLikelySpokenPt(int power, int toughness) =>
    (power == toughness && power >= 1 && power <= 9) ||
    _asymmetricSpokenPts.contains((power, toughness));

({int count, int power, int toughness})? _trySplitCollapsedCountAndPt(
  String rawDigits,
) {
  final match = RegExp(r'^(\d+?)([0-9])([0-9])$').firstMatch(rawDigits);
  if (match == null) return null;
  final candCount = int.parse(match.group(1)!);
  final candP = int.parse(match.group(2)!);
  final candT = int.parse(match.group(3)!);
  if (candCount >= 1 && _isLikelySpokenPt(candP, candT)) {
    return (
      count: candCount.clamp(1, 9999),
      power: candP,
      toughness: candT,
    );
  }
  return null;
}

({int power, int toughness})? _trySplitTwoDigitPt(String rawDigits) {
  if (!RegExp(r'^\d{2}$').hasMatch(rawDigits)) return null;
  final power = int.parse(rawDigits[0]);
  final toughness = int.parse(rawDigits[1]);
  if (!_isLikelySpokenPt(power, toughness)) return null;
  return (power: power, toughness: toughness);
}

const Set<String> _singleWordMtgKeywords = {
  'flying',
  'hexproof',
  'vigilance',
  'haste',
  'trample',
  'lifelink',
  'deathtouch',
  'menace',
  'reach',
  'indestructible',
  'defender',
  'prowess',
  'flash',
  'shroud',
  'infect',
  'wither',
  'undying',
  'persist',
  'decayed',
  'exalted',
  'myriad',
  'extort',
  'changeling',
  'convoke',
  'flanking',
  'horsemanship',
  'shadow',
  'skulk',
  'intimidate',
  'fear',
  'first_strike',
  'double_strike',
  'battle_cry',
  'split_second',
  'living_weapon',
};

const Map<String, int> _unitWords = {
  'zero': 0,
  'a': 1,
  'an': 1,
  'one': 1,
  'won': 1,
  'two': 2,
  'to': 2,
  'too': 2,
  'three': 3,
  'four': 4,
  'for': 4,
  'five': 5,
  'six': 6,
  'seven': 7,
  'eight': 8,
  'ate': 8,
  'nine': 9,
  'ten': 10,
  'eleven': 11,
  'twelve': 12,
  'thirteen': 13,
  'fourteen': 14,
  'fifteen': 15,
  'sixteen': 16,
  'seventeen': 17,
  'eighteen': 18,
  'nineteen': 19,
};

const Map<String, int> _tensWords = {
  'twenty': 20,
  'thirty': 30,
  'forty': 40,
  'fifty': 50,
  'sixty': 60,
  'seventy': 70,
  'eighty': 80,
  'ninety': 90,
};

const Map<String, List<MtgColor>> _colorKeywords = {
  'white': [MtgColor.white],
  'blue': [MtgColor.blue],
  'black': [MtgColor.black],
  'red': [MtgColor.red],
  'green': [MtgColor.green],
  'colorless': [MtgColor.colorless],
  'colourless': [MtgColor.colorless],
  'azorius': [MtgColor.white, MtgColor.blue],
  'dimir': [MtgColor.blue, MtgColor.black],
  'rakdos': [MtgColor.black, MtgColor.red],
  'gruul': [MtgColor.red, MtgColor.green],
  'selesnya': [MtgColor.green, MtgColor.white],
  'orzhov': [MtgColor.white, MtgColor.black],
  'izzet': [MtgColor.blue, MtgColor.red],
  'golgari': [MtgColor.black, MtgColor.green],
  'boros': [MtgColor.red, MtgColor.white],
  'simic': [MtgColor.green, MtgColor.blue],
};

/// Result of parsing a voice command that toggles an enhancer or P/T multiplier.
class VoiceEnhancerToggle {
  const VoiceEnhancerToggle({
    required this.enable,
    this.cardId,
    this.cardName,
    this.isPtMultiplier = false,
    this.resetAll = false,
  });

  final bool enable;
  final String? cardId;
  final String? cardName;
  final bool isPtMultiplier;
  final bool resetAll;
}

/// Parses voice commands that enable, disable, or reset token doublers and
/// Power/Toughness multipliers (e.g. "turn on Banner of Kinship", "enable Parallel Lives").
VoiceEnhancerToggle? parseVoiceEnhancerToggle(String rawTranscript) {
  final text = rawTranscript
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r"[’']"), '')
      .replaceAll(RegExp(r'[.!?;:]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (text.isEmpty) return null;

  if (RegExp(
    r'^(?:please\s+)?(?:reset|clear)\s+(?:all\s+)?(?:token\s+)?(?:multipliers?|doublers?|enhancers?|buffs?)$',
  ).hasMatch(text)) {
    return const VoiceEnhancerToggle(enable: false, resetAll: true);
  }

  final toggleMatch = RegExp(
    r'^(?:please\s+)?(turn\s+on|enable|activate|add|use|turn\s+off|disable|deactivate|remove)\s+(.+)$',
  ).firstMatch(text);
  if (toggleMatch == null) return null;

  final verb = toggleMatch.group(1)!;
  final enable = verb == 'turn on' ||
      verb == 'enable' ||
      verb == 'activate' ||
      verb == 'add' ||
      verb == 'use' ||
      verb.startsWith('turn');
  if (verb == 'turn off' ||
      verb == 'disable' ||
      verb == 'deactivate' ||
      verb == 'remove') {
    // explicitly false
  }
  final isEnable = enable &&
      verb != 'turn off' &&
      verb != 'disable' &&
      verb != 'deactivate' &&
      verb != 'remove';

  final target = toggleMatch
      .group(2)!
      .replaceAll(RegExp(r'\b(?:card|multiplier|doubler|enhancer)\b'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (target.isEmpty) return null;

  for (final card in kKnownEnhancerCards) {
    final lowerName = card.name.toLowerCase().replaceAll(',', '');
    final shortName = lowerName.split(' ').take(2).join(' ');
    if (target == lowerName ||
        lowerName.startsWith(target) ||
        (target.length >= 5 && shortName == target)) {
      return VoiceEnhancerToggle(
        enable: isEnable,
        cardId: card.id,
        cardName: card.name,
        isPtMultiplier: false,
      );
    }
  }

  for (final card in kKnownPtMultiplierCards) {
    final lowerName = card.name.toLowerCase().replaceAll(',', '');
    final shortName = lowerName.split(' ').take(2).join(' ');
    if (target == lowerName ||
        lowerName.startsWith(target) ||
        (target.length >= 5 && shortName == target) ||
        (card.id == 'banner_of_kinship' && target == 'banner') ||
        (card.id == 'craterhoof_behemoth' && target == 'craterhoof')) {
      return VoiceEnhancerToggle(
        enable: isEnable,
        cardId: card.id,
        cardName: card.name,
        isPtMultiplier: true,
      );
    }
  }

  return null;
}

/// Parses a spoken MTG voice transcript into one or more [BoardCommand]s.
///
/// Supports multi-command chaining in a single breath (e.g. "make 4 goblins
/// and give them haste" or "make 5 goblins and tap 3 treasures") and pronoun
/// resolution (`them`, `it`, `those`) using [lastTokenName].
List<BoardCommand> parseVoiceCommands(
  String rawTranscript, {
  Map<String, String> customAliases = const {},
  String? lastTokenName,
}) {
  final normalized = _normalizeTranscript(rawTranscript);
  if (normalized.isEmpty) return const [];

  final chainSplit = RegExp(
    r'\s*(?:,?\s*(?:and\s+then|then)|,?\s+and)\s+(?=(?:please\s+)?(?:create|make|spawn|put|generate|tap|untap|remove|destroy|sacrifice|sac|crack|kill|exile|give|grant|buff|clear|wipe|add\s+(?:\d+|a|an|one|two|three|four|five|six|seven|eight|nine|ten|\+1/\+1|-1/-1|1/1|[a-z]+\s+(?:to|onto))))',
  );

  final segments = normalized
      .split(chainSplit)
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  if (segments.length >= 2) {
    final commands = <BoardCommand>[];
    var currentLastToken = lastTokenName;
    for (final segment in segments) {
      final cmd = parseVoiceCommand(
        segment,
        customAliases: customAliases,
        lastTokenName: currentLastToken,
      );
      if (cmd == null) {
        commands.clear();
        break;
      }
      commands.add(cmd);
      currentLastToken = _extractCommandTokenName(cmd) ?? currentLastToken;
    }
    if (commands.length >= 2) {
      return commands;
    }
  }

  final single = parseVoiceCommand(
    rawTranscript,
    customAliases: customAliases,
    lastTokenName: lastTokenName,
  );
  return single == null ? const [] : [single];
}

String? _extractCommandTokenName(BoardCommand command) {
  return switch (command) {
    CreateTokensCommand(:final name) => name,
    ModifyCountersCommand(:final tokenName) => tokenName,
    SetTappedCommand(:final tokenName) => tokenName,
    RemoveTokensCommand(:final tokenName) => tokenName,
    UpdateTokenGroupCommand(:final tokenName) => tokenName,
    UntapAllCommand() || ClearBoardCommand() => null,
  };
}

String _normalizeTranscript(String rawTranscript) {
  var text = rawTranscript
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r"[’']s\b"), '')
      .replaceAll(RegExp(r"[’']"), '')
      .replaceAll(RegExp(r'(?<=[a-z])-(?=[a-z])'), ' ')
      .replaceAll(RegExp(r'[.!?;:]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  text = text
      .replaceFirst(
        RegExp(
          r'^(?:please\s+|can\s+you\s+|could\s+you\s+|go\s+ahead\s+and\s+|i\s+want\s+to\s+|id\s+like\s+to\s+|let\s+me\s+|lets\s+)+',
        ),
        '',
      )
      .trim();
  text = text.replaceAllMapped(
    RegExp(r'\b(\d+)\s*[x×]\s*(?=\d|[a-z])'),
    (m) => '${m.group(1)} ',
  );
  return text;
}

/// Parses a spoken MTG voice transcript into a discrete [BoardCommand],
/// or returns `null` if no actionable command could be extracted.
BoardCommand? parseVoiceCommand(
  String rawTranscript, {
  Map<String, String> customAliases = const {},
  String? lastTokenName,
}) {
  var text = _normalizeTranscript(rawTranscript);

  if (text.isEmpty) return null;

  if (customAliases.isNotEmpty) {
    final sortedKeys = customAliases.keys
        .map((k) => k.trim().toLowerCase())
        .where((k) => k.isNotEmpty)
        .toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final key in sortedKeys) {
      final replacement = customAliases[key]?.trim().toLowerCase();
      if (replacement == null || replacement.isEmpty) continue;
      text = text.replaceAll(
        RegExp('(?<!\\w)${RegExp.escape(key)}s?(?!\\w)'),
        replacement,
      );
    }
    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  final normalizedLastToken = lastTokenName?.trim();
  final hasLastToken =
      normalizedLastToken != null && normalizedLastToken.isNotEmpty;

  // 1. Global untap / wipe shortcuts:
  if (RegExp(r'^(?:please\s+)?untap\s+(?:all|everything|all\s+tokens?)$')
      .hasMatch(text)) {
    return UntapAllCommand(source: CommandSource.voice);
  }

  if (RegExp(
    r'^(?:please\s+)?(?:clear\s+(?:the\s+)?board|board\s+wipe|wipe\s+(?:the\s+)?board|reset\s+(?:the\s+)?board|(?:remove|destroy|delete|clear)\s+(?:all|every)\s+tokens?)$',
  ).hasMatch(text)) {
    return ClearBoardCommand(source: CommandSource.voice);
  }

  // 2. Tap / Untap targeted commands ("tap all zombies", "tap all creatures", "tap 3 goblins"):
  final tapMatch =
      RegExp(r'^(?:please\s+)?(tap|untap)\s+(.+)$').firstMatch(text);
  if (tapMatch != null) {
    final isTapped = tapMatch.group(1) == 'tap';
    final targetClause = tapMatch.group(2)!.replaceAll(',', ' ').trim();
    return _parseTapClause(
      targetClause,
      isTapped: isTapped,
      lastTokenName: hasLastToken ? normalizedLastToken : null,
    );
  }

  // 3. Counter modification commands MUST be checked BEFORE creation verbs
  // so "add 3 +1/+1 counters to Saprolings" or "put 2 1/1 counters on Zombies"
  // buffs existing creatures rather than creating new tokens!
  final counterModCmd = _tryParseCounterModification(
    text,
    lastTokenName: hasLastToken ? normalizedLastToken : null,
  );
  if (counterModCmd != null) {
    return counterModCmd;
  }

  // 4. Keyword modification commands on existing tokens:
  // e.g. "give all Goblins Flying", "give 2 Soldiers Lifelink", "grant Trample to all creatures"
  final keywordModCmd = _tryParseKeywordModification(
    text,
    lastTokenName: hasLastToken ? normalizedLastToken : null,
  );
  if (keywordModCmd != null) {
    return keywordModCmd;
  }

  // 4. Removal / sacrifice commands ("remove 4 goblin tokens", "sacrifice a treasure"):
  final removeMatch = RegExp(
    r'^(?:please\s+)?(?:remove|destroy|sacrifice|sac|crack|delete|kill|exile)\s+(.+)$',
  ).firstMatch(text);
  if (removeMatch != null) {
    final verb = text.split(' ').firstWhere((w) => w != 'please');
    final isActivation = verb == 'sacrifice' || verb == 'sac' || verb == 'crack';
    return _parseRemovalClause(
      removeMatch.group(1)!.replaceAll(',', ' ').trim(),
      isActivation: isActivation,
      lastTokenName: hasLastToken ? normalizedLastToken : null,
    );
  }

  // 5. Creation commands (with explicit verb or direct quantity + token phrase):
  final createVerbMatch = RegExp(
    r'^(?:please\s+)?(?:create|make|add|spawn|put|generate)\s+(.+)$',
  ).firstMatch(text);
  if (createVerbMatch != null) {
    return _parseCreationClause(createVerbMatch.group(1)!.trim());
  }

  return _parseCreationClause(text, requireExplicitSignal: true);
}

String _resolvePronounTarget(String rawTarget, String? lastTokenName) {
  if (lastTokenName == null || lastTokenName.trim().isEmpty) return rawTarget;
  final lower = rawTarget.trim().toLowerCase();
  if (lower == 'them' ||
      lower == 'it' ||
      lower == 'those' ||
      lower == 'of them') {
    return lastTokenName.trim();
  }
  return rawTarget;
}

BoardCommand? _parseTapClause(
  String clause, {
  required bool isTapped,
  String? lastTokenName,
}) {
  if (RegExp(r'^(?:all\s+|every\s+)?creatures?$').hasMatch(clause)) {
    return SetTappedCommand(
      allCreatures: true,
      isTapped: isTapped,
      source: CommandSource.voice,
    );
  }

  if (RegExp(r'^(?:all|everything|all\s+tokens?)$').hasMatch(clause)) {
    return isTapped
        ? SetTappedCommand(
            allCreatures: true,
            isTapped: true,
            source: CommandSource.voice,
          )
        : UntapAllCommand(source: CommandSource.voice);
  }

  final allNamedMatch =
      RegExp(r'^(?:all|every)(?:\s+of\s+(?:the|my))?\s+(.+)$')
          .firstMatch(clause);
  if (allNamedMatch != null) {
    final target = _resolveCanonicalDisplayName(
      _resolvePronounTarget(allNamedMatch.group(1)!, lastTokenName),
    );
    if (target.isEmpty) return null;
    return SetTappedCommand(
      tokenName: target,
      isTapped: isTapped,
      source: CommandSource.voice,
    );
  }

  final words = clause.split(RegExp(r'\s+'));
  final qty = _consumeLeadingNumber(words, startIndex: 0);
  if (qty != null) {
    if (qty.$1 <= 0) return null;
    final rawTarget = words.sublist(qty.$2).join(' ');
    final target = _resolveCanonicalDisplayName(
      _resolvePronounTarget(rawTarget, lastTokenName),
    );
    if (target.isEmpty) return null;
    return SetTappedCommand(
      tokenName: target,
      count: qty.$1,
      isTapped: isTapped,
      source: CommandSource.voice,
    );
  }

  // Bare plural/singular e.g. "tap zombies" or "tap them" -> taps all matching
  final target = _resolveCanonicalDisplayName(
    _resolvePronounTarget(clause, lastTokenName),
  );
  if (target.isEmpty) return null;
  return SetTappedCommand(
    tokenName: target,
    isTapped: isTapped,
    source: CommandSource.voice,
  );
}

/// Detects spoken counter-buff / counter-removal intents on existing tokens:
/// - "add 3 +1/+1 counters to saprolings"
/// - "put two 1/1 counters on my zombies"
/// - "put a +1/+1 counter on all creatures"
/// - "give saproling 2 +1/+1 counters"
/// - "remove a +1/+1 counter from soldier"
BoardCommand? _tryParseCounterModification(
  String rawText, {
  String? lastTokenName,
}) {
  final normalized = _normalizeCounterSymbols(rawText.replaceAll(',', ' '))
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  // Pattern A: "(add|put|place|give|remove|take) [N] [+1/+1|-1/-1|1/1] counter(s) (to|on|onto|from) <target>"
  final addToTarget = RegExp(
    r'^(?:please\s+)?(add|put|place|give|remove|take)\s+(?:([a-z0-9-]+(?:\s+[a-z0-9-]+)?)\s+)?(?:(\+1/\+1|-1/-1|1/1|1\s+1)\s+)?counters?\s+(?:to|on|onto|from)\s+(.+)$',
  ).firstMatch(normalized);

  if (addToTarget != null) {
    final verb = addToTarget.group(1)!;
    final rawQty = addToTarget.group(2)?.trim();
    final kind = addToTarget.group(3)?.trim() ?? '+1/+1';
    final rawTarget = addToTarget.group(4)!.trim();

    final magnitude = _parseQuantityPhrase(rawQty);
    final isNegative =
        verb == 'remove' || verb == 'take' || kind == '-1/-1';
    final delta = isNegative ? -magnitude : magnitude;

    return _buildCounterTargetCommand(
      rawTarget,
      delta: delta,
      lastTokenName: lastTokenName,
    );
  }

  // Pattern B: "give <target> [N] [+1/+1|-1/-1|1/1] counter(s)"
  final giveTarget = RegExp(
    r'^(?:please\s+)?give\s+(.+?)\s+(?:([a-z0-9-]+(?:\s+[a-z0-9-]+)?)\s+)?(?:(\+1/\+1|-1/-1|1/1|1\s+1)\s+)?counters?$',
  ).firstMatch(normalized);

  if (giveTarget != null) {
    final rawTarget = giveTarget.group(1)!.trim();
    final rawQty = giveTarget.group(2)?.trim();
    final kind = giveTarget.group(3)?.trim() ?? '+1/+1';
    final magnitude = _parseQuantityPhrase(rawQty);
    final delta = kind == '-1/-1' ? -magnitude : magnitude;
    return _buildCounterTargetCommand(
      rawTarget,
      delta: delta,
      lastTokenName: lastTokenName,
    );
  }

  // Pattern C: "buff <target> [by N]"
  final buffTarget = RegExp(
    r'^(?:please\s+)?buff\s+(.+?)(?:\s+by\s+([a-z0-9-]+))?$',
  ).firstMatch(normalized);
  if (buffTarget != null) {
    final rawTarget = buffTarget.group(1)!.trim();
    final magnitude = _parseQuantityPhrase(buffTarget.group(2)?.trim());
    return _buildCounterTargetCommand(
      rawTarget,
      delta: magnitude,
      lastTokenName: lastTokenName,
    );
  }

  return null;
}

BoardCommand? _buildCounterTargetCommand(
  String rawTarget, {
  required int delta,
  String? lastTokenName,
}) {
  final stripped = _resolvePronounTarget(
    rawTarget.replaceAll(RegExp(r'^(?:my|the|existing)\s+'), '').trim(),
    lastTokenName,
  );

  if (RegExp(r'^(?:all|every|each)\s+creatures?$').hasMatch(stripped) ||
      stripped == 'creatures' ||
      stripped == 'everything') {
    return ModifyCountersCommand(
      allCreatures: true,
      delta: delta,
      source: CommandSource.voice,
    );
  }

  // e.g. "all saprolings" -> buff entire matching stack(s)
  final allMatch =
      RegExp(r'^(?:all|every|each)(?:\s+of\s+(?:the|my))?\s+(.+)$')
          .firstMatch(stripped);
  if (allMatch != null) {
    final name = _resolveCanonicalDisplayName(
      _resolvePronounTarget(allMatch.group(1)!, lastTokenName),
    );
    if (name.isEmpty) return null;
    return ModifyCountersCommand(
      tokenName: name,
      delta: delta,
      source: CommandSource.voice,
    );
  }

  // Check if user specified a subset count e.g. "on 1 saproling" vs "on saprolings":
  final words = stripped.split(RegExp(r'\s+'));
  final leadingNum = _consumeLeadingNumber(words, startIndex: 0);
  if (leadingNum != null && leadingNum.$2 < words.length) {
    final name = _resolveCanonicalDisplayName(
      _resolvePronounTarget(words.sublist(leadingNum.$2).join(' '), lastTokenName),
    );
    if (name.isEmpty) return null;
    return ModifyCountersCommand(
      tokenName: name,
      count: leadingNum.$1 <= 0 ? 1 : leadingNum.$1,
      delta: delta,
      source: CommandSource.voice,
    );
  }

  final name = _resolveCanonicalDisplayName(stripped);
  if (name.isEmpty) return null;
  return ModifyCountersCommand(
    tokenName: name,
    delta: delta,
    source: CommandSource.voice,
  );
}

const Map<String, String> _kPhoneticKeywordAliases = {
  'vigilents': 'vigilance',
  'vigilants': 'vigilance',
  'vigilent': 'vigilance',
  'vigilant': 'vigilance',
  'hexpro': 'hexproof',
  'lifeling': 'lifelink',
  'indestructable': 'indestructible',
  'trampl': 'trample',
  'menacing': 'menace',
  'first_right': 'first_strike',
  'double_right': 'double_strike',
};

int _levenshteinDistance(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;

  var prev = List<int>.generate(b.length + 1, (i) => i);
  var curr = List<int>.filled(b.length + 1, 0);

  for (var i = 1; i <= a.length; i++) {
    curr[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      final del = prev[j] + 1;
      final ins = curr[j - 1] + 1;
      final sub = prev[j - 1] + cost;
      curr[j] = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
    }
    final tmp = prev;
    prev = curr;
    curr = tmp;
  }
  return prev[b.length];
}

String? _resolveKnownKeywordToken(String kw) {
  final norm = kw.toLowerCase().trim().replaceAll(RegExp(r'[\s-]+'), '_');
  if (norm.isEmpty) return null;
  if (_singleWordMtgKeywords.contains(norm)) return norm;
  if (norm.startsWith('ward_') ||
      norm.startsWith('toxic_') ||
      norm.startsWith('annihilator_')) {
    return norm;
  }
  final alias = _kPhoneticKeywordAliases[norm];
  if (alias != null) return alias;

  if (norm.length >= 6 && !norm.contains('_')) {
    final maxDist = norm.length >= 10 ? 2 : 1;
    String? bestMatch;
    var bestDist = maxDist + 1;
    for (final candidate in _singleWordMtgKeywords) {
      if (candidate.contains('_') || candidate.length < 6) continue;
      if ((candidate.length - norm.length).abs() > maxDist) continue;
      final dist = _levenshteinDistance(norm, candidate);
      if (dist <= maxDist && dist < bestDist) {
        bestDist = dist;
        bestMatch = candidate;
      }
    }
    return bestMatch;
  }

  return null;
}

bool _isKnownKeyword(String kw) => _resolveKnownKeywordToken(kw) != null;

BoardCommand? _tryParseKeywordModification(
  String text, {
  String? lastTokenName,
}) {
  // 1. "grant <keywords> to <target>" or "add <keywords> to <target>"
  final grantMatch = RegExp(
    r'^(?:please\s+)?(?:grant|add)\s+(.+?)\s+(?:to|onto)\s+(.+)$',
  ).firstMatch(text);
  if (grantMatch != null) {
    final rawKeywords = grantMatch.group(1)!.trim();
    final rawTarget = grantMatch.group(2)!.trim();
    final kws = _parseKeywordsClause(rawKeywords);
    if (kws.isNotEmpty && kws.every(_isKnownKeyword)) {
      return _buildKeywordUpdateCommand(
        rawTarget: rawTarget,
        keywordsToAdd: kws,
        lastTokenName: lastTokenName,
      );
    }
  }

  // 2. "remove <keywords> from <target>" or "take <keywords> (away)? from <target>"
  final removeMatch = RegExp(
    r'^(?:please\s+)?(?:remove|take)\s+(.+?)\s+(?:away\s+from|from)\s+(.+)$',
  ).firstMatch(text);
  if (removeMatch != null) {
    final rawKeywords = removeMatch.group(1)!.trim();
    final rawTarget = removeMatch.group(2)!.trim();
    final kws = _parseKeywordsClause(rawKeywords);
    if (kws.isNotEmpty && kws.every(_isKnownKeyword)) {
      return _buildKeywordUpdateCommand(
        rawTarget: rawTarget,
        keywordsToRemove: kws,
        lastTokenName: lastTokenName,
      );
    }
  }

  // 3. "give <target> <keywords>"
  final giveMatch = RegExp(r'^(?:please\s+)?give\s+(.+)$').firstMatch(text);
  if (giveMatch != null) {
    final remainder = giveMatch.group(1)!.trim();

    // Check "all creatures <keywords>":
    final allCreaturesMatch = RegExp(
      r'^(?:all\s+|every\s+|each\s+)?creatures?\s+(.+)$',
    ).firstMatch(remainder);
    if (allCreaturesMatch != null) {
      final kws = _parseKeywordsClause(allCreaturesMatch.group(1)!);
      if (kws.isNotEmpty && kws.every(_isKnownKeyword)) {
        return _buildKeywordUpdateCommand(
          rawTarget: 'all creatures',
          keywordsToAdd: kws,
          lastTokenName: lastTokenName,
        );
      }
    }

    // Try splitting words from front to back to capture the longest valid
    // trailing keyword clause (e.g. "give all angels flying in vigilance"
    // must match target="all angels" + keywords=["Flying", "Vigilance"],
    // not target="all angels flying in" + keywords=["Vigilance"]).
    final words = remainder.split(RegExp(r'\s+'));
    for (var i = 1; i < words.length; i++) {
      final possibleTarget = words.sublist(0, i).join(' ');
      final possibleKeywords = words.sublist(i).join(' ');
      final kws = _parseKeywordsClause(possibleKeywords);
      if (kws.isNotEmpty && kws.every(_isKnownKeyword)) {
        final cmd = _buildKeywordUpdateCommand(
          rawTarget: possibleTarget,
          keywordsToAdd: kws,
          lastTokenName: lastTokenName,
        );
        if (cmd != null) return cmd;
      }
    }
  }

  return null;
}

BoardCommand? _buildKeywordUpdateCommand({
  required String rawTarget,
  List<String> keywordsToAdd = const [],
  List<String> keywordsToRemove = const [],
  String? lastTokenName,
}) {
  if (keywordsToAdd.isEmpty && keywordsToRemove.isEmpty) return null;

  final stripped = _resolvePronounTarget(
    rawTarget.replaceAll(RegExp(r'^(?:my|the|existing)\s+'), '').trim(),
    lastTokenName,
  );

  if (RegExp(r'^(?:all\s+|every\s+|each\s+)?(?:creatures?|tokens?|of\s+them)?$').hasMatch(stripped) ||
      stripped == 'everything' ||
      stripped == 'all') {
    return UpdateTokenGroupCommand(
      allCreatures: true,
      keywordsToAdd: keywordsToAdd,
      keywordsToRemove: keywordsToRemove,
      source: CommandSource.voice,
    );
  }

  // e.g. "all saprolings" -> all matching
  final allMatch =
      RegExp(r'^(?:all|every|each)(?:\s+of\s+(?:the|my))?\s+(.+)$')
          .firstMatch(stripped);
  if (allMatch != null) {
    final name = _resolveCanonicalDisplayName(
      _resolvePronounTarget(allMatch.group(1)!, lastTokenName),
    );
    if (name.isEmpty || name == 'Creature' || name == 'Token') {
      return UpdateTokenGroupCommand(
        allCreatures: true,
        keywordsToAdd: keywordsToAdd,
        keywordsToRemove: keywordsToRemove,
        source: CommandSource.voice,
      );
    }
    return UpdateTokenGroupCommand(
      tokenName: name,
      keywordsToAdd: keywordsToAdd,
      keywordsToRemove: keywordsToRemove,
      source: CommandSource.voice,
    );
  }

  // Check if user specified a subset count e.g. "2 soldiers" or "a goblin":
  final words = stripped.split(RegExp(r'\s+'));
  final leadingNum = _consumeLeadingNumber(words, startIndex: 0);
  if (leadingNum != null && leadingNum.$2 < words.length) {
    final name = _resolveCanonicalDisplayName(
      _resolvePronounTarget(words.sublist(leadingNum.$2).join(' '), lastTokenName),
    );
    if (name.isEmpty) return null;
    return UpdateTokenGroupCommand(
      tokenName: name,
      count: leadingNum.$1 <= 0 ? 1 : leadingNum.$1,
      keywordsToAdd: keywordsToAdd,
      keywordsToRemove: keywordsToRemove,
      source: CommandSource.voice,
    );
  }

  final name = _resolveCanonicalDisplayName(stripped);
  if (name.isEmpty) return null;
  return UpdateTokenGroupCommand(
    tokenName: name,
    keywordsToAdd: keywordsToAdd,
    keywordsToRemove: keywordsToRemove,
    source: CommandSource.voice,
  );
}

int _parseQuantityPhrase(String? rawQty) {
  if (rawQty == null || rawQty.isEmpty) return 1;
  final parts = rawQty.replaceAll('-', ' ').split(RegExp(r'\s+'));
  final parsed = _consumeLeadingNumber(parts, startIndex: 0);
  final value = parsed?.$1 ?? 1;
  return value <= 0 ? 1 : value;
}

String _normalizeCounterSymbols(String input) {
  return input
      .replaceAll(
        RegExp(
          r'(?:\+\s*1\s*/\s*\+\s*1|\+\s*1\s+\+\s*1|plus\s+(?:one|1)\s*(?:/|\s+)\s*plus\s+(?:one|1)|plus\s+(?:one|1))',
        ),
        '+1/+1',
      )
      .replaceAll(
        RegExp(
          r'(?:-\s*1\s*/\s*-\s*1|-\s*1\s+-\s*1|minus\s+(?:one|1)\s*(?:/|\s+)\s*minus\s+(?:one|1)|minus\s+(?:one|1))',
        ),
        '-1/-1',
      );
}

BoardCommand? _parseRemovalClause(
  String clause, {
  bool isActivation = false,
  String? lastTokenName,
}) {
  final allMatch =
      RegExp(r'^(?:all|every)(?:\s+of\s+(?:the|my))?\s+(.+)$')
          .firstMatch(clause);
  if (allMatch != null) {
    final displayName = _resolveCanonicalDisplayName(
      _resolvePronounTarget(allMatch.group(1)!, lastTokenName),
    );
    if (displayName.isEmpty) return null;
    return RemoveTokensCommand(
      tokenName: displayName,
      count: null,
      isActivation: isActivation,
      source: CommandSource.voice,
    );
  }

  final tokens = clause.split(RegExp(r'\s+'));
  final parsedQty = _consumeLeadingNumber(tokens, startIndex: 0);
  if (parsedQty != null && parsedQty.$1 <= 0) return null;
  final count = parsedQty?.$1 ?? 1;
  final remainderTokens =
      parsedQty != null ? tokens.sublist(parsedQty.$2) : tokens;
  final displayName = _resolveCanonicalDisplayName(
    _resolvePronounTarget(remainderTokens.join(' '), lastTokenName),
  );

  if (displayName.isEmpty) return null;
  return RemoveTokensCommand(
    tokenName: displayName,
    count: count,
    isActivation: isActivation,
    source: CommandSource.voice,
  );
}

BoardCommand? _parseCreationClause(
  String clause, {
  bool requireExplicitSignal = false,
}) {
  var working = _normalizeCounterSymbols(clause);
  var plusOneCounters = 0;

  // 1a. "with <N> +1/+1 counters and <keywords>"
  final counterThenKeywordsRegex = RegExp(
    r'\b(?:with|having)\s+([a-z0-9-]+(?:\s+[a-z0-9-]+)?)\s+(\+1/\+1|-1/-1|1/1|1\s+1)\s+counters?(?:\s+on\s+(?:it|them|each))?\s*(?:,\s*(?:and\s+)?|\s+and\s+)',
  );
  final counterFirstMatch = counterThenKeywordsRegex.firstMatch(working);
  if (counterFirstMatch != null) {
    plusOneCounters = _extractSignedCounterCount(
      counterFirstMatch.group(1)!,
      counterFirstMatch.group(2)!,
    );
    working = working.replaceRange(
      counterFirstMatch.start,
      counterFirstMatch.end,
      ' with ',
    );
  } else {
    // 1b. Standalone "with <N> +1/+1 counters" or trailing "and <N> +1/+1 counters"
    final counterClauseRegex = RegExp(
      r'(?:,\s*)?\b(?:with|and|having)\s+([a-z0-9-]+(?:\s+[a-z0-9-]+)?)\s+(\+1/\+1|-1/-1|1/1|1\s+1)\s+counters?(?:\s+on\s+(?:it|them|each))?\b',
    );
    final counterMatch = counterClauseRegex.firstMatch(working);
    if (counterMatch != null) {
      plusOneCounters = _extractSignedCounterCount(
        counterMatch.group(1)!,
        counterMatch.group(2)!,
      );
      working = working.replaceRange(counterMatch.start, counterMatch.end, ' ');
    }
  }

  // 2. Extract keyword abilities clause ("with hex proof and flying", "they have flying and lifelink"):
  var keywords = const <String>[];
  var isTapped = false;
  final enteringTappedRegex = RegExp(
    r'(?:\band\s+)?(?:entering|enters|enter|coming\s+in|comes\s+in|come\s+in|that\s+enters?|that\s+enter|in)?\s*\btapped\b',
  );
  final keywordClauseRegex = RegExp(
    r'\b(?:with|having|that\s+has|that\s+have|they\s+have|which\s+has|which\s+have)\s+(.+)$',
  );
  final keywordMatch = keywordClauseRegex.firstMatch(working);
  if (keywordMatch != null) {
    var rawTail = keywordMatch.group(1)!.trim();
    if (enteringTappedRegex.hasMatch(rawTail)) {
      rawTail = rawTail.replaceAll(enteringTappedRegex, ' ').trim();
      isTapped = true;
    }
    working = working.substring(0, keywordMatch.start).trim();
    keywords = _parseKeywordsClause(rawTail);
  }

  // 3. Extract "tapped" modifier (including "entering tapped", "comes in tapped"):
  if (enteringTappedRegex.hasMatch(working)) {
    isTapped = true;
    working = working.replaceAll(enteringTappedRegex, ' ');
  }

  working = working
      .replaceAll(RegExp(r'\b(?:of\s+them|that\s+are|that\s+is)\b'), ' ')
      .replaceAll(',', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  working = working
      .replaceFirst(
        RegExp(r'^(?:me\s+|us\s+|some\s+|like\s+|about\s+|around\s+)+'),
        '',
      )
      .trim();
  if (working.isEmpty) return null;

  // 4. Tokenize to extract leading quantity & optional base Power/Toughness:
  final words = working.replaceAll('-', ' ').split(RegExp(r'\s+'));
  var cursor = 0;

  if (words.isNotEmpty &&
      RegExp(r'^\d+$').hasMatch(words[0]) &&
      int.tryParse(words[0]) == null) {
    return null;
  }

  // Handle glued count + slash P/T such as "51/1 goblins" or "a 51/1 goblin".
  var gluedCursor = 0;
  if (words.length >= 2 && (words[0] == 'a' || words[0] == 'an')) {
    gluedCursor = 1;
  }
  if (gluedCursor + 1 < words.length) {
    final gluedSlashMatch =
        RegExp(r'^(\d+)([0-9])/([0-9])$').firstMatch(words[gluedCursor]);
    if (gluedSlashMatch != null) {
      final candCount = int.parse(gluedSlashMatch.group(1)!);
      final candP = int.parse(gluedSlashMatch.group(2)!);
      final candT = int.parse(gluedSlashMatch.group(3)!);
      if (candCount >= 1 &&
          int.parse('${gluedSlashMatch.group(1)}${gluedSlashMatch.group(2)}') !=
              candT &&
          _isLikelySpokenPt(candP, candT)) {
        return _buildCreateCommand(
          remainingPhrase: words.sublist(gluedCursor + 1).join(' '),
          count: candCount.clamp(1, 9999),
          explicitPower: candP,
          explicitToughness: candT,
          keywords: keywords,
          plusOneCounters: plusOneCounters,
          isTapped: isTapped,
          hasExplicitSignal: true,
        );
      }
    }
  }

  final leadingCount = _consumeLeadingNumber(words, startIndex: cursor);
  final hasExplicitCount = leadingCount != null;
  var count = (leadingCount?.$1 ?? 1).clamp(1, 9999);
  if (leadingCount != null) {
    cursor = leadingCount.$2;
  }

  if (cursor >= words.length) return null;

  int? explicitPower;
  int? explicitToughness;

  // Handle leading article + collapsed 3+ digits (e.g. "a 511 goblin").
  if (cursor == 1 &&
      (words[0] == 'a' || words[0] == 'an') &&
      cursor + 1 < words.length &&
      RegExp(r'^\d{3,}$').hasMatch(words[cursor])) {
    final collapsed = _trySplitCollapsedCountAndPt(words[cursor]);
    if (collapsed != null) {
      count = collapsed.count;
      explicitPower = collapsed.power;
      explicitToughness = collapsed.toughness;
      cursor += 1;
    }
  }

  if (cursor >= words.length) return null;
  final restJoined = words.sublist(cursor).join(' ');

  // Case A: "4/4", "20/20", "3 by 3", "1 slash 1", "twenty by twenty"
  if (explicitPower == null) {
    final slashPtMatch = RegExp(
      r'^(\d+|zero|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|twenty)\s*(?:/|slash|by)\s*(\d+|zero|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|twenty)\b',
    ).firstMatch(restJoined);

    if (slashPtMatch != null) {
      explicitPower = _parseSingleNumberToken(slashPtMatch.group(1)!);
      explicitToughness = _parseSingleNumberToken(slashPtMatch.group(2)!);
      final remainingAfterPt = restJoined.substring(slashPtMatch.end).trim();
      return _buildCreateCommand(
        remainingPhrase: remainingAfterPt,
        count: count,
        explicitPower: explicitPower,
        explicitToughness: explicitToughness,
        keywords: keywords,
        plusOneCounters: plusOneCounters,
        isTapped: isTapped,
        hasExplicitSignal: true,
      );
    }
  }

  // Case B0: STT glued count+power and separated toughness (e.g. "51 1 goblins")
  if (explicitPower == null &&
      leadingCount != null &&
      leadingCount.$2 == 1 &&
      cursor + 1 < words.length &&
      RegExp(r'^\d{2,}$').hasMatch(words[0]) &&
      RegExp(r'^[0-9]$').hasMatch(words[cursor])) {
    final splitMatch = RegExp(r'^(\d+)([0-9])$').firstMatch(words[0]);
    if (splitMatch != null) {
      final candCount = int.parse(splitMatch.group(1)!);
      final candP = int.parse(splitMatch.group(2)!);
      final candT = int.parse(words[cursor]);
      if (candCount >= 1 && _isLikelySpokenPt(candP, candT)) {
        count = candCount.clamp(1, 9999);
        explicitPower = candP;
        explicitToughness = candT;
        cursor += 1;
      }
    }
  }

  // Case B: Adjacent spoken/digit P/T such as "4 4", "one one", "2 2"
  if (explicitPower == null && cursor + 2 < words.length) {
    final pCandidate =
        _parseSingleNumberToken(words[cursor], allowHomophones: false);
    final tCandidate =
        _parseSingleNumberToken(words[cursor + 1], allowHomophones: false);
    if (pCandidate != null && tCandidate != null) {
      explicitPower = pCandidate;
      explicitToughness = tCandidate;
      cursor += 2;
    }
  }

  // Case C: STT collapsed "4/4" -> "44", "1/1" -> "11", "2/1" -> "21" right after an explicit count:
  if (explicitPower == null &&
      hasExplicitCount &&
      cursor + 1 < words.length) {
    final splitPt = _trySplitTwoDigitPt(words[cursor]);
    if (splitPt != null) {
      explicitPower = splitPt.power;
      explicitToughness = splitPt.toughness;
      cursor += 1;
    }
  }

  // Case D: STT collapsed count and P/T into a single token (e.g. "511 goblins" -> 5x 1/1, "422 knights" -> 4x 2/2)
  if (explicitPower == null &&
      leadingCount != null &&
      leadingCount.$2 == 1 &&
      RegExp(r'^\d{3,}$').hasMatch(words[0])) {
    final collapsed = _trySplitCollapsedCountAndPt(words[0]);
    if (collapsed != null) {
      count = collapsed.count;
      explicitPower = collapsed.power;
      explicitToughness = collapsed.toughness;
    }
  }

  final remainingPhrase = words.sublist(cursor).join(' ');
  final hasTokenKeyword = RegExp(r'\btokens?\b').hasMatch(remainingPhrase);

  return _buildCreateCommand(
    remainingPhrase: remainingPhrase,
    count: count,
    explicitPower: explicitPower,
    explicitToughness: explicitToughness,
    keywords: keywords,
    plusOneCounters: plusOneCounters,
    isTapped: isTapped,
    hasExplicitSignal: !requireExplicitSignal ||
        (hasExplicitCount &&
            (explicitPower != null ||
                keywords.isNotEmpty ||
                hasTokenKeyword ||
                _matchesPresetPhrase(remainingPhrase))),
  );
}

int _extractSignedCounterCount(String rawCounterQty, String counterKind) {
  final countVal = _parseQuantityPhrase(rawCounterQty);
  return counterKind == '-1/-1' ? -countVal : countVal;
}

List<String> _parseKeywordsClause(String rawClause) {
  const fastSpeechConnectors = {
    'in',
    'n',
    'an',
    'a',
    'on',
    'of',
    'to',
    'the',
    'then',
  };

  var normalized = rawClause
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\bhex\s+proof\b'), 'hexproof')
      .replaceAll(RegExp(r'\bhex\s+pro\b'), 'hexproof')
      .replaceAll(RegExp(r'\blife\s+link\b'), 'lifelink')
      .replaceAll(RegExp(r'\blife\s+ling\b'), 'lifelink')
      .replaceAll(RegExp(r'\bdeath\s+touch\b'), 'deathtouch')
      .replaceAll(RegExp(r'\bin\s+destructible\b'), 'indestructible')
      .replaceAll(RegExp(r'\bvigilant\b'), 'vigilance')
      .replaceAll(RegExp(r'\bfirst\s+strike\b'), 'first_strike')
      .replaceAll(RegExp(r'\bfirst\s+right\b'), 'first_strike')
      .replaceAll(RegExp(r'\bdouble\s+strike\b'), 'double_strike')
      .replaceAll(RegExp(r'\bdouble\s+right\b'), 'double_strike')
      .replaceAll(RegExp(r'\bbattle\s+cry\b'), 'battle_cry')
      .replaceAll(RegExp(r'\bsplit\s+second\b'), 'split_second')
      .replaceAll(RegExp(r'\bliving\s+weapon\b'), 'living_weapon')
      .replaceAll(
        RegExp(r'\b(?:keywords?|ability|abilities|on\s+it|on\s+them)\b'),
        ' ',
      );

  // Combine parameterized keywords like "ward 2" or "toxic two" into single tokens
  // so they participate in fast-speech keyword separation alongside single words.
  normalized = normalized.replaceAllMapped(
    RegExp(
      r'\b(ward|toxic|annihilator)\s+(\d+|zero|one|two|three|four|five|six|seven|eight|nine|ten)\b',
    ),
    (m) => '${m.group(1)}_${m.group(2)}',
  );

  final rawSegments = normalized.split(
    RegExp(r'\s*(?:,|;|\band\b|\bplus\b|\bwith\b|\balso\b|&|\+)\s*'),
  );
  final parsed = <String>[];
  final seenLower = <String>{};

  void addFormatted(String raw) {
    final formatted = _formatKeywordLabel(raw);
    final key = formatted.toLowerCase();
    if (formatted.isNotEmpty && seenLower.add(key)) {
      parsed.add(formatted);
    }
  }

  for (final rawSeg in rawSegments) {
    final seg = rawSeg.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (seg.isEmpty) continue;

    final parts = seg.split(' ');
    final resolvedParts = parts.map(_resolveKnownKeywordToken).toList();
    final hasKnownKw = resolvedParts.any((r) => r != null);
    final onlyKeywordsAndConnectors = List.generate(parts.length, (i) {
      return resolvedParts[i] != null || fastSpeechConnectors.contains(parts[i]);
    }).every((ok) => ok);

    if (hasKnownKw && onlyKeywordsAndConnectors) {
      for (final resolved in resolvedParts) {
        if (resolved != null) {
          addFormatted(resolved);
        }
      }
    } else {
      addFormatted(seg);
    }
  }

  return parsed;
}

String _formatKeywordLabel(String raw) {
  var cleaned = raw.replaceAll('_', ' ').trim();
  final parts = cleaned.split(RegExp(r'\s+'));
  if (parts.length == 2 &&
      (parts[0] == 'ward' ||
          parts[0] == 'toxic' ||
          parts[0] == 'annihilator')) {
    final numVal = _parseSingleNumberToken(parts[1], allowHomophones: false);
    if (numVal != null) {
      cleaned = '${parts[0]} $numVal';
    }
  }
  return _toTitleCase(cleaned);
}

BoardCommand? _buildCreateCommand({
  required String remainingPhrase,
  required int count,
  required int? explicitPower,
  required int? explicitToughness,
  required List<String> keywords,
  required int plusOneCounters,
  required bool isTapped,
  required bool hasExplicitSignal,
}) {
  if (!hasExplicitSignal) return null;

  final extractedColors = <MtgColor>[];
  final nameWords = <String>[];

  for (final word in remainingPhrase.split(RegExp(r'\s+'))) {
    if (word.isEmpty) continue;
    final mappedColors = _colorKeywords[word];
    if (mappedColors != null) {
      extractedColors.addAll(mappedColors);
      continue;
    }
    if (word == 'and' && extractedColors.isNotEmpty && nameWords.isEmpty) {
      continue;
    }
    nameWords.add(word);
  }

  var resolvedCount = count;
  var resolvedPower = explicitPower;
  var resolvedToughness = explicitToughness;
  if (nameWords.length >= 2 &&
      RegExp(r'^\d+$').hasMatch(nameWords.first) &&
      _matchesPresetPhrase(nameWords.sublist(1).join(' '))) {
    final collapsed = _trySplitCollapsedCountAndPt(nameWords.first);
    final twoDigit = _trySplitTwoDigitPt(nameWords.first);
    if (collapsed != null && resolvedPower == null) {
      resolvedCount = collapsed.count;
      resolvedPower = collapsed.power;
      resolvedToughness = collapsed.toughness;
      nameWords.removeAt(0);
    } else if (twoDigit != null && resolvedPower == null) {
      resolvedPower = twoDigit.power;
      resolvedToughness = twoDigit.toughness;
      nameWords.removeAt(0);
    } else if (resolvedPower == null &&
        nameWords.first == resolvedCount.toString() &&
        int.tryParse(nameWords.first) != null) {
      // Handles "create 20 20 marit lage" where the leading 20 was consumed as
      // count and the second 20 sits right before a known preset name.
      final pt = int.parse(nameWords.first);
      resolvedCount = 1;
      resolvedPower = pt;
      resolvedToughness = pt;
      nameWords.removeAt(0);
    }
  }

  // Peel inline MTG keywords placed anywhere before/after the token noun
  // (e.g. "create 2 flying vigilance angels") as long as at least one noun remains.
  final inlineKeywords = <String>[];
  final remainingNameWords = <String>[];
  var idx = 0;
  while (idx < nameWords.length) {
    if (idx + 1 < nameWords.length) {
      final pair = '${nameWords[idx]} ${nameWords[idx + 1]}';
      const pairAliases = {
        'first strike': 'first_strike',
        'first right': 'first_strike',
        'double strike': 'double_strike',
        'double right': 'double_strike',
        'hex proof': 'hexproof',
        'hex pro': 'hexproof',
        'life link': 'lifelink',
        'life ling': 'lifelink',
        'death touch': 'deathtouch',
        'battle cry': 'battle_cry',
        'split second': 'split_second',
        'living weapon': 'living_weapon',
      };
      final pairMapped = pairAliases[pair];
      if (pairMapped != null) {
        inlineKeywords.add(_formatKeywordLabel(pairMapped));
        idx += 2;
        continue;
      }
      if ((nameWords[idx] == 'ward' ||
              nameWords[idx] == 'toxic' ||
              nameWords[idx] == 'annihilator') &&
          _parseSingleNumberToken(nameWords[idx + 1], allowHomophones: false) !=
              null) {
        inlineKeywords
            .add(_formatKeywordLabel('${nameWords[idx]}_${nameWords[idx + 1]}'));
        idx += 2;
        continue;
      }
    }
    final resolvedKw = _resolveKnownKeywordToken(nameWords[idx]);
    if (resolvedKw != null) {
      inlineKeywords.add(_formatKeywordLabel(resolvedKw));
      idx += 1;
      continue;
    }
    remainingNameWords.add(nameWords[idx]);
    idx += 1;
  }

  final effectiveNameWords =
      remainingNameWords.isNotEmpty ? remainingNameWords : nameWords;
  var cleanedName = _cleanTokenName(effectiveNameWords.join(' '));
  if (cleanedName.isEmpty) {
    if (RegExp(r'\btokens?\b').hasMatch(remainingPhrase)) {
      cleanedName = 'Token';
    } else {
      return null;
    }
  }

  final aliasedKey = resolvePhoneticTokenNoun(
    cleanedName,
    _knownTokenPresets.keys,
  );
  final preset = _knownTokenPresets[aliasedKey];
  final mergedKeywords = <String>[];
  final seenKeywords = <String>{};
  void addKw(String kw) {
    final trimmed = kw.trim();
    if (trimmed.isEmpty) return;
    if (seenKeywords.add(trimmed.toLowerCase())) {
      mergedKeywords.add(trimmed);
    }
  }

  if (preset != null) {
    for (final kw in preset.defaultKeywords) {
      addKw(kw);
    }
  }
  if (remainingNameWords.isNotEmpty) {
    for (final kw in inlineKeywords) {
      addKw(kw);
    }
  }
  for (final kw in keywords) {
    addKw(kw);
  }

  final hasExplicitPt = resolvedPower != null && resolvedToughness != null;

  final isCreature = (hasExplicitPt || mergedKeywords.isNotEmpty)
      ? true
      : (preset?.isCreature ?? true);
  final basePower = resolvedPower ?? preset?.basePower ?? 1;
  final baseToughness = resolvedToughness ?? preset?.baseToughness ?? 1;
  final colors = extractedColors.isNotEmpty
      ? extractedColors
      : (preset?.colors ?? const [MtgColor.colorless]);
  final displayName = preset?.canonicalName ?? _toTitleCase(aliasedKey);

  return CreateTokensCommand(
    name: displayName,
    count: resolvedCount,
    isCreature: isCreature,
    basePower: basePower,
    baseToughness: baseToughness,
    colors: colors,
    keywords: mergedKeywords,
    plusOneCounters: plusOneCounters,
    isTapped: isTapped,
    source: CommandSource.voice,
  );
}

bool _matchesPresetPhrase(String phrase) {
  final cleaned = resolvePhoneticTokenNoun(phrase, _knownTokenPresets.keys);
  return _knownTokenPresets.containsKey(cleaned);
}

String _resolveCanonicalDisplayName(String raw) {
  final cleaned = _cleanTokenName(raw);
  if (cleaned.isEmpty) return '';
  final aliased = resolvePhoneticTokenNoun(cleaned, _knownTokenPresets.keys);
  return _knownTokenPresets[aliased]?.canonicalName ?? _toTitleCase(aliased);
}

(int, int)? _consumeLeadingNumber(
  List<String> words, {
  required int startIndex,
}) {
  if (startIndex >= words.length) return null;

  final first = words[startIndex];
  final directInt = int.tryParse(first);
  if (directInt != null) {
    return (directInt, startIndex + 1);
  }

  if (_tensWords.containsKey(first)) {
    var value = _tensWords[first]!;
    var next = startIndex + 1;
    if (next < words.length) {
      final unit = _unitWords[words[next]];
      if (unit != null && unit >= 1 && unit <= 9) {
        value += unit;
        next += 1;
      }
    }
    return (value, next);
  }

  if (_unitWords.containsKey(first)) {
    final unit = _unitWords[first]!;
    var next = startIndex + 1;
    if (next < words.length && words[next] == 'hundred') {
      return (unit * 100, next + 1);
    }
    return (unit, next);
  }

  if (first == 'hundred') {
    return (100, startIndex + 1);
  }

  return null;
}

int? _parseSingleNumberToken(String token, {bool allowHomophones = true}) {
  final direct = int.tryParse(token);
  if (direct != null) return direct;
  if (!allowHomophones &&
      (token == 'to' ||
          token == 'too' ||
          token == 'for' ||
          token == 'a' ||
          token == 'an')) {
    return null;
  }
  return _unitWords[token] ?? _tensWords[token];
}

String _cleanTokenName(String raw) {
  const filler = {
    'token',
    'tokens',
    'creature',
    'creatures',
    'artifact',
    'artifacts',
    'enchantment',
    'of',
    'the',
    'my',
    'existing',
  };

  final kept = raw
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty && !filler.contains(w))
      .toList();
  if (kept.isEmpty) return '';

  kept[kept.length - 1] = _singularizeWord(kept.last);
  final joined = kept.join(' ').trim();
  return resolvePhoneticTokenNoun(joined, _knownTokenPresets.keys);
}

String _singularizeWord(String word) {
  if (word.endsWith('ves') && word.length > 4) {
    return '${word.substring(0, word.length - 3)}f';
  }
  if (word.endsWith('ies') && word.length > 4) {
    final stem = word.substring(0, word.length - 3);
    if (stem == 'faer' || stem == 'zomb') return '${stem}ie';
    return '${stem}y';
  }
  if (word.endsWith('es') &&
      (word.endsWith('ches') ||
          word.endsWith('shes') ||
          word.endsWith('xes') ||
          word.endsWith('sses'))) {
    return word.substring(0, normalizedLength(word, 2));
  }
  if (word.endsWith('s') && !word.endsWith('ss') && word.length > 2) {
    return word.substring(0, word.length - 1);
  }
  return word;
}

int normalizedLength(String s, int subtract) => s.length - subtract;

String _toTitleCase(String text) {
  return text
      .split(' ')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}
