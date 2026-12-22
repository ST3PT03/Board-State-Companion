import 'package:flutter/foundation.dart';

import '../models/card_finish.dart';
import '../models/token_group.dart';

/// Identifies where a [BoardCommand] originated.
enum CommandSource {
  touchUi('touch_ui'),
  voice('voice'),
  omniPuck('omni_puck'),
  peerSync('peer_sync');

  const CommandSource(this.wireValue);

  final String wireValue;

  static CommandSource fromWire(String? value) {
    return CommandSource.values.firstWhere(
      (s) => s.wireValue == value,
      orElse: () => CommandSource.touchUi,
    );
  }
}

/// Sealed command contract for all mutations to [BoardState].
@immutable
sealed class BoardCommand {
  BoardCommand({this.source = CommandSource.touchUi, DateTime? timestamp})
      : timestamp = timestamp ?? DateTime.now().toUtc();

  final CommandSource source;
  final DateTime timestamp;

  String get commandType;

  Map<String, dynamic> toJson();

  static BoardCommand fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String?;
    final source = CommandSource.fromWire(json['source'] as String?);
    final timestamp = json['timestamp'] != null
        ? DateTime.parse(json['timestamp'] as String).toUtc()
        : DateTime.now().toUtc();

    return switch (type) {
      CreateTokensCommand.wireType => CreateTokensCommand(
          name: json['name'] as String,
          count: json['count'] as int? ?? 1,
          isCreature: json['isCreature'] as bool? ?? true,
          basePower: json['basePower'] as int? ?? 1,
          baseToughness: json['baseToughness'] as int? ?? 1,
          colors: (json['colors'] as List<dynamic>?)
                  ?.map((c) => MtgColor.fromCode(c as String))
                  .toList() ??
              const [MtgColor.colorless],
          keywords: (json['keywords'] as List<dynamic>?)
                  ?.map((k) => k as String)
                  .toList() ??
              const [],
          plusOneCounters: json['plusOneCounters'] as int? ?? 0,
          isTapped: json['isTapped'] as bool? ?? false,
          hasSummoningSickness: json['hasSummoningSickness'] as bool?,
          source: source,
          timestamp: timestamp,
        ),
      RemoveTokensCommand.wireType => RemoveTokensCommand(
          groupId: json['groupId'] as String?,
          tokenName: json['tokenName'] as String?,
          count: json['count'] as int?,
          isActivation: json['isActivation'] as bool? ?? false,
          source: source,
          timestamp: timestamp,
        ),
      SetTappedCommand.wireType => SetTappedCommand(
          groupId: json['groupId'] as String?,
          tokenName: json['tokenName'] as String?,
          allCreatures: json['allCreatures'] as bool? ?? false,
          isTapped: json['isTapped'] as bool,
          count: json['count'] as int?,
          source: source,
          timestamp: timestamp,
        ),
      UntapAllCommand.wireType => UntapAllCommand(
          source: source,
          timestamp: timestamp,
        ),
      ModifyCountersCommand.wireType => ModifyCountersCommand(
          groupId: json['groupId'] as String?,
          tokenName: json['tokenName'] as String?,
          allCreatures: json['allCreatures'] as bool? ?? false,
          delta: json['delta'] as int,
          count: json['count'] as int?,
          source: source,
          timestamp: timestamp,
        ),
      ClearBoardCommand.wireType => ClearBoardCommand(
          source: source,
          timestamp: timestamp,
        ),
      UpdateTokenGroupCommand.wireType => UpdateTokenGroupCommand(
          groupId: json['groupId'] as String?,
          tokenName: json['tokenName'] as String?,
          allCreatures: json['allCreatures'] as bool? ?? false,
          count: json['count'] as int?,
          keywordsToAdd: (json['keywordsToAdd'] as List<dynamic>?)
                  ?.whereType<String>()
                  .toList() ??
              const [],
          keywordsToRemove: (json['keywordsToRemove'] as List<dynamic>?)
                  ?.whereType<String>()
                  .toList() ??
              const [],
          setKeywords: (json['setKeywords'] as List<dynamic>?)
              ?.whereType<String>()
              .toList(),
          finish: json['finish'] != null
              ? CardFinish.fromName(json['finish'] as String)
              : null,
          clearFinish: json['clearFinish'] as bool? ?? false,
          hasSummoningSickness: json['hasSummoningSickness'] as bool?,
          source: source,
          timestamp: timestamp,
        ),
      _ => throw FormatException('Unknown BoardCommand type: $type'),
    };
  }

  Map<String, dynamic> _baseJson() => {
        'type': commandType,
        'source': source.wireValue,
        'timestamp': timestamp.toIso8601String(),
      };
}

/// Creates (or merges into an existing identical stack) [count] tokens.
final class CreateTokensCommand extends BoardCommand {
  CreateTokensCommand({
    required this.name,
    this.count = 1,
    this.isCreature = true,
    this.basePower = 1,
    this.baseToughness = 1,
    this.colors = const [MtgColor.colorless],
    this.keywords = const [],
    this.plusOneCounters = 0,
    this.isTapped = false,
    this.hasSummoningSickness,
    super.source,
    super.timestamp,
  });

  static const wireType = 'create_tokens';

  final String name;
  final int count;
  final bool isCreature;
  final int basePower;
  final int baseToughness;
  final List<MtgColor> colors;
  final List<String> keywords;
  final int plusOneCounters;
  final bool isTapped;
  final bool? hasSummoningSickness;

  CreateTokensCommand copyWith({
    String? name,
    int? count,
    bool? isCreature,
    int? basePower,
    int? baseToughness,
    List<MtgColor>? colors,
    List<String>? keywords,
    int? plusOneCounters,
    bool? isTapped,
    bool? hasSummoningSickness,
    CommandSource? source,
    DateTime? timestamp,
  }) {
    return CreateTokensCommand(
      name: name ?? this.name,
      count: count ?? this.count,
      isCreature: isCreature ?? this.isCreature,
      basePower: basePower ?? this.basePower,
      baseToughness: baseToughness ?? this.baseToughness,
      colors: colors ?? this.colors,
      keywords: keywords ?? this.keywords,
      plusOneCounters: plusOneCounters ?? this.plusOneCounters,
      isTapped: isTapped ?? this.isTapped,
      hasSummoningSickness:
          hasSummoningSickness ?? this.hasSummoningSickness,
      source: source ?? this.source,
      timestamp: timestamp ?? this.timestamp,
    );
  }

  @override
  String get commandType => wireType;

  @override
  Map<String, dynamic> toJson() => {
        ..._baseJson(),
        'name': name,
        'count': count,
        'isCreature': isCreature,
        'basePower': basePower,
        'baseToughness': baseToughness,
        'colors': colors.map((c) => c.code).toList(),
        if (keywords.isNotEmpty) 'keywords': keywords,
        'plusOneCounters': plusOneCounters,
        'isTapped': isTapped,
        if (hasSummoningSickness != null)
          'hasSummoningSickness': hasSummoningSickness,
      };
}

/// Removes tokens either from a specific [groupId] (UI/Omni-Puck) or matching
/// [tokenName] (voice commands like "remove 3 Goblin tokens").
///
/// [isActivation] indicates the token was sacrificed to activate its ability
/// (e.g., cracking a Treasure or Clue), allowing distinct audio/UI feedback.
final class RemoveTokensCommand extends BoardCommand {
  RemoveTokensCommand({
    this.groupId,
    this.tokenName,
    this.count,
    this.isActivation = false,
    super.source,
    super.timestamp,
  })  : assert(
          groupId != null || tokenName != null,
          'Either groupId or tokenName must be provided.',
        ),
        assert(count == null || count > 0, 'Count must be positive when set.');

  static const wireType = 'remove_tokens';

  final String? groupId;
  final String? tokenName;
  final int? count;
  final bool isActivation;

  @override
  String get commandType => wireType;

  @override
  Map<String, dynamic> toJson() => {
        ..._baseJson(),
        if (groupId != null) 'groupId': groupId,
        if (tokenName != null) 'tokenName': tokenName,
        if (count != null) 'count': count,
        if (isActivation) 'isActivation': isActivation,
      };
}

/// Taps or untaps tokens by [groupId], by [tokenName] (e.g., "tap all Zombies"),
/// or across [allCreatures] (e.g., "tap all creatures").
final class SetTappedCommand extends BoardCommand {
  SetTappedCommand({
    this.groupId,
    this.tokenName,
    this.allCreatures = false,
    required this.isTapped,
    this.count,
    super.source,
    super.timestamp,
  })  : assert(
          groupId != null || tokenName != null || allCreatures,
          'Must specify groupId, tokenName, or allCreatures.',
        ),
        assert(count == null || count > 0, 'Count must be positive when set.');

  static const wireType = 'set_tapped';

  final String? groupId;
  final String? tokenName;
  final bool allCreatures;
  final bool isTapped;
  final int? count;

  @override
  String get commandType => wireType;

  @override
  Map<String, dynamic> toJson() => {
        ..._baseJson(),
        if (groupId != null) 'groupId': groupId,
        if (tokenName != null) 'tokenName': tokenName,
        if (allCreatures) 'allCreatures': allCreatures,
        'isTapped': isTapped,
        if (count != null) 'count': count,
      };
}

/// Untaps all tokens on the board and re-merges identical sibling stacks.
final class UntapAllCommand extends BoardCommand {
  UntapAllCommand({super.source, super.timestamp});

  static const wireType = 'untap_all';

  @override
  String get commandType => wireType;

  @override
  Map<String, dynamic> toJson() => _baseJson();
}

/// Adds or removes `+1/+1` counters ([delta]) on a specific [groupId],
/// matching [tokenName] (e.g., "put 3 +1/+1 counters on Saprolings"), or across
/// [allCreatures] (e.g., "put a +1/+1 counter on all creatures").
final class ModifyCountersCommand extends BoardCommand {
  ModifyCountersCommand({
    this.groupId,
    this.tokenName,
    this.allCreatures = false,
    required this.delta,
    this.count,
    super.source,
    super.timestamp,
  })  : assert(
          groupId != null || tokenName != null || allCreatures,
          'Must specify groupId, tokenName, or allCreatures.',
        ),
        assert(count == null || count > 0, 'Count must be positive when set.');

  static const wireType = 'modify_counters';

  final String? groupId;
  final String? tokenName;
  final bool allCreatures;
  final int delta;
  final int? count;

  @override
  String get commandType => wireType;

  @override
  Map<String, dynamic> toJson() => {
        ..._baseJson(),
        if (groupId != null) 'groupId': groupId,
        if (tokenName != null) 'tokenName': tokenName,
        if (allCreatures) 'allCreatures': allCreatures,
        'delta': delta,
        if (count != null) 'count': count,
      };
}

/// Clears all tokens from the board (board wipe / new game).
final class ClearBoardCommand extends BoardCommand {
  ClearBoardCommand({super.source, super.timestamp});

  static const wireType = 'clear_board';

  @override
  String get commandType => wireType;

  @override
  Map<String, dynamic> toJson() => _baseJson();
}

/// Updates keywords or finish on a specific [groupId], by [tokenName], or across
/// [allCreatures], optionally splitting off [count] tokens if only a subset of the stack receives the changes.
final class UpdateTokenGroupCommand extends BoardCommand {
  UpdateTokenGroupCommand({
    this.groupId,
    this.tokenName,
    this.allCreatures = false,
    this.count,
    this.keywordsToAdd = const [],
    this.keywordsToRemove = const [],
    this.setKeywords,
    this.finish,
    this.clearFinish = false,
    this.hasSummoningSickness,
    super.source,
    super.timestamp,
  })  : assert(
          groupId != null || tokenName != null || allCreatures,
          'Must specify groupId, tokenName, or allCreatures.',
        ),
        assert(count == null || count > 0, 'Count must be positive when set.');

  static const wireType = 'update_token_group';

  final String? groupId;
  final String? tokenName;
  final bool allCreatures;
  final int? count;
  final List<String> keywordsToAdd;
  final List<String> keywordsToRemove;
  final List<String>? setKeywords;
  final CardFinish? finish;
  final bool clearFinish;
  final bool? hasSummoningSickness;

  @override
  String get commandType => wireType;

  @override
  Map<String, dynamic> toJson() => {
        ..._baseJson(),
        if (groupId != null) 'groupId': groupId,
        if (tokenName != null) 'tokenName': tokenName,
        if (allCreatures) 'allCreatures': allCreatures,
        if (count != null) 'count': count,
        if (keywordsToAdd.isNotEmpty) 'keywordsToAdd': keywordsToAdd,
        if (keywordsToRemove.isNotEmpty) 'keywordsToRemove': keywordsToRemove,
        if (setKeywords != null) 'setKeywords': setKeywords,
        if (finish != null) 'finish': finish!.name,
        if (clearFinish) 'clearFinish': clearFinish,
        if (hasSummoningSickness != null)
          'hasSummoningSickness': hasSummoningSickness,
      };
}
