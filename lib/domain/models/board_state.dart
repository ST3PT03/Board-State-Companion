import 'package:flutter/foundation.dart';

import 'token_group.dart';

/// Immutable snapshot of a player's battlefield state.
///
/// Scoped with [playerId] and [playerName] so Phase 1 single-player tracking
/// expands cleanly into multi-phone Commander pod state synchronization later.
@immutable
class BoardState {
  BoardState({
    required this.playerId,
    required this.playerName,
    List<TokenGroup> tokenGroups = const [],
  }) : tokenGroups = List.unmodifiable(tokenGroups);

  factory BoardState.initial({
    String playerId = 'local-player-1',
    String playerName = 'Player 1',
  }) {
    return BoardState(
      playerId: playerId,
      playerName: playerName,
      tokenGroups: const [],
    );
  }

  final String playerId;
  final String playerName;
  final List<TokenGroup> tokenGroups;

  /// Total number of individual tokens across all stacks on the battlefield.
  int get totalTokenCount =>
      tokenGroups.fold(0, (sum, group) => sum + group.count);

  /// Total number of untapped tokens currently available.
  int get untappedTokenCount => tokenGroups
      .where((group) => !group.isTapped)
      .fold(0, (sum, group) => sum + group.count);

  /// Looks up a specific [TokenGroup] by its stable [id].
  TokenGroup? findById(String id) {
    for (final group in tokenGroups) {
      if (group.id == id) return group;
    }
    return null;
  }

  BoardState copyWith({
    String? playerId,
    String? playerName,
    List<TokenGroup>? tokenGroups,
  }) {
    return BoardState(
      playerId: playerId ?? this.playerId,
      playerName: playerName ?? this.playerName,
      tokenGroups: tokenGroups ?? this.tokenGroups,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'playerId': playerId,
      'playerName': playerName,
      'tokenGroups': tokenGroups.map((g) => g.toJson()).toList(),
    };
  }

  factory BoardState.fromJson(Map<String, dynamic> json) {
    final rawGroups = (json['tokenGroups'] as List<dynamic>?)
            ?.map((e) => TokenGroup.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];

    return BoardState(
      playerId: json['playerId'] as String? ?? 'local-player-1',
      playerName: json['playerName'] as String? ?? 'Player 1',
      tokenGroups: rawGroups,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BoardState &&
        other.playerId == playerId &&
        other.playerName == playerName &&
        listEquals(other.tokenGroups, tokenGroups);
  }

  @override
  int get hashCode => Object.hash(
        playerId,
        playerName,
        Object.hashAll(tokenGroups),
      );
}
