import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/models/pod_player.dart';
import '../services/pod_sync/pod_lan_service.dart';
import 'commander_hud_notifier.dart';

@immutable
class PodRoomState {
  const PodRoomState({
    this.isConnected = false,
    this.isHost = false,
    this.roomCode,
    required this.localPlayerId,
    this.players = const {},
    this.hostIp,
    this.statusMessage,
  });

  final bool isConnected;
  final bool isHost;
  final String? roomCode;
  final String localPlayerId;
  final Map<String, PodPlayer> players;
  final String? hostIp;
  final String? statusMessage;

  PodPlayer? get localPlayer => players[localPlayerId];

  List<PodPlayer> get remotePlayers =>
      players.values.where((p) => p.id != localPlayerId).toList();

  PodRoomState copyWith({
    bool? isConnected,
    bool? isHost,
    String? roomCode,
    String? localPlayerId,
    Map<String, PodPlayer>? players,
    String? hostIp,
    String? statusMessage,
  }) {
    return PodRoomState(
      isConnected: isConnected ?? this.isConnected,
      isHost: isHost ?? this.isHost,
      roomCode: roomCode ?? this.roomCode,
      localPlayerId: localPlayerId ?? this.localPlayerId,
      players: players ?? Map<String, PodPlayer>.from(this.players),
      hostIp: hostIp ?? this.hostIp,
      statusMessage: statusMessage ?? this.statusMessage,
    );
  }
}

final podLanServiceProvider = Provider<PodLanService>((ref) {
  final service = PodLanService();
  ref.onDispose(() => service.stop());
  return service;
});

final podRoomProvider =
    NotifierProvider<PodRoomNotifier, PodRoomState>(PodRoomNotifier.new);

class PodRoomNotifier extends Notifier<PodRoomState> {
  static final String _initialPlayerId = _generateUniqueId();

  static String _generateUniqueId() {
    final rand = Random();
    return 'p_${DateTime.now().millisecondsSinceEpoch}_${rand.nextInt(9999)}';
  }

  static String generateRoomCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rand = Random();
    return List.generate(4, (_) => chars[rand.nextInt(chars.length)]).join();
  }

  PodLanService get _lanService => ref.read(podLanServiceProvider);

  bool get lastLanPermissionDenied => _lanService.lastPermissionDenied;

  @override
  PodRoomState build() {
    final lan = ref.watch(podLanServiceProvider);
    lan.onPodStateUpdated = _handleRemoteStateUpdate;
    lan.onStatusLog = (msg) {
      state = state.copyWith(statusMessage: msg);
    };

    return PodRoomState(
      localPlayerId: _initialPlayerId,
      players: {
        _initialPlayerId: PodPlayer(
          id: _initialPlayerId,
          name: 'You',
          commanderName: 'Your Commander',
          life: 40,
          poison: 0,
          commanderTax: 0,
        ),
      },
    );
  }

  /// Starts hosting a multiplayer Commander room.
  Future<bool> hostRoom({
    String? name,
    String? commanderName,
    String? code,
  }) async {
    final roomCode = code ?? generateRoomCode();
    final localId = state.localPlayerId;
    final hostPlayer = PodPlayer(
      id: localId,
      name: (name?.trim().isNotEmpty == true) ? name!.trim() : 'Player 1 (Host)',
      commanderName: (commanderName?.trim().isNotEmpty == true)
          ? commanderName!.trim()
          : 'Commander',
      life: state.localPlayer?.life ?? 40,
      poison: state.localPlayer?.poison ?? 0,
      commanderTax: state.localPlayer?.commanderTax ?? 0,
      isHost: true,
    );

    final roster = <String, PodPlayer>{localId: hostPlayer};
    final ok = await _lanService.startHost(
      roomCode: roomCode,
      hostPlayer: hostPlayer,
      playerRoster: roster,
    );

    if (ok) {
      state = state.copyWith(
        isConnected: true,
        isHost: true,
        roomCode: roomCode,
        hostIp: _lanService.localIp,
        players: roster,
        statusMessage: 'Hosting Room $roomCode (${_lanService.localIp})',
      );
    }
    return ok;
  }

  /// Joins an existing Commander pod room by 4-digit code or direct IP.
  Future<bool> joinRoom({
    required String roomCode,
    String? name,
    String? commanderName,
    String? directIp,
  }) async {
    final localId = state.localPlayerId;
    final localPlayer = PodPlayer(
      id: localId,
      name: (name?.trim().isNotEmpty == true) ? name!.trim() : 'Player',
      commanderName: (commanderName?.trim().isNotEmpty == true)
          ? commanderName!.trim()
          : 'Commander',
      life: state.localPlayer?.life ?? 40,
      poison: state.localPlayer?.poison ?? 0,
      commanderTax: state.localPlayer?.commanderTax ?? 0,
      isHost: false,
    );

    final ok = await _lanService.joinRoom(
      roomCode: roomCode,
      localPlayer: localPlayer,
      directIp: directIp,
    );

    if (ok) {
      state = state.copyWith(
        isConnected: true,
        isHost: false,
        roomCode: roomCode.toUpperCase().trim(),
        players: {localId: localPlayer},
        statusMessage: 'Joined Pod $roomCode',
      );
    }
    return ok;
  }

  /// Scans local Wi-Fi for any active Pod Rooms without needing to type a code.
  Future<List<DiscoveredPodRoom>> scanNearbyPods() {
    return _lanService.scanForActivePods();
  }

  /// Leaves the active multiplayer pod room.
  Future<void> leaveRoom() async {
    await _lanService.stop();
    final local = state.localPlayer ??
        PodPlayer(
          id: state.localPlayerId,
          name: 'You',
        );
    state = state.copyWith(
      isConnected: false,
      isHost: false,
      roomCode: null,
      hostIp: null,
      players: {state.localPlayerId: local},
      statusMessage: 'Disconnected from Pod',
    );
  }

  /// Syncs local life/poison/tax changes from the CommanderMiniHud out to the table.
  void syncFromHud({
    required int life,
    required int poison,
    required int commanderTax,
  }) {
    final currentLocal = state.localPlayer;
    if (currentLocal == null) return;

    final updated = currentLocal.copyWith(
      life: life,
      poison: poison,
      commanderTax: commanderTax,
    );

    final updatedPlayers = Map<String, PodPlayer>.from(state.players);
    updatedPlayers[state.localPlayerId] = updated;
    state = state.copyWith(players: updatedPlayers);

    if (state.isConnected) {
      _lanService.broadcastRoster(updatedPlayers);
    }
  }

  /// Records Commander Damage dealt to the local player by a specific opponent's commander.
  void recordCommanderDamageFrom(String opponentPlayerId, int delta) {
    final local = state.localPlayer;
    if (local == null) return;

    final currentDmg =
        local.commanderDamageReceivedFrom[opponentPlayerId] ?? 0;
    final newDmg = max(0, currentDmg + delta);

    final updatedDmgMap =
        Map<String, int>.from(local.commanderDamageReceivedFrom);
    updatedDmgMap[opponentPlayerId] = newDmg;

    // MTG rule: Combat damage from a commander reduces life total:
    final newLife = max(0, local.life - delta);

    final updatedLocal = local.copyWith(
      commanderDamageReceivedFrom: updatedDmgMap,
      life: newLife,
    );

    final updatedPlayers = Map<String, PodPlayer>.from(state.players);
    updatedPlayers[state.localPlayerId] = updatedLocal;
    state = state.copyWith(players: updatedPlayers);

    // Keep the main HUD life counter in sync:
    ref.read(commanderHudProvider.notifier).adjustLife(-delta);

    if (state.isConnected) {
      _lanService.broadcastRoster(updatedPlayers);
    }
  }

  /// Adds a tabletop opponent (for playing locally on 1 device or before joining a room).
  void addLocalOpponent({String? name, String? commanderName}) {
    final id = _generateUniqueId();
    final count = state.remotePlayers.length + 1;
    final opp = PodPlayer(
      id: id,
      name: (name?.trim().isNotEmpty == true) ? name!.trim() : 'Player $count',
      commanderName: (commanderName?.trim().isNotEmpty == true)
          ? commanderName!.trim()
          : 'Commander $count',
      life: 40,
      poison: 0,
      commanderTax: 0,
      isLocalManual: true,
    );

    final updatedPlayers = Map<String, PodPlayer>.from(state.players);
    updatedPlayers[id] = opp;
    state = state.copyWith(players: updatedPlayers);

    if (state.isConnected) {
      _lanService.broadcastRoster(updatedPlayers);
    }
  }

  /// Removes an opponent from the table.
  void removeOpponent(String opponentId) {
    final updatedPlayers = Map<String, PodPlayer>.from(state.players);
    updatedPlayers.remove(opponentId);

    // Also remove from local player's commander damage received:
    final local = state.localPlayer;
    if (local != null) {
      final updatedDmg =
          Map<String, int>.from(local.commanderDamageReceivedFrom);
      updatedDmg.remove(opponentId);
      updatedPlayers[state.localPlayerId] =
          local.copyWith(commanderDamageReceivedFrom: updatedDmg);
    }

    state = state.copyWith(players: updatedPlayers);

    if (state.isConnected) {
      _lanService.broadcastRoster(updatedPlayers);
    }
  }

  /// Adjusts an opponent's life total directly from the table.
  void adjustOpponentLife(String opponentId, int delta) {
    final opp = state.players[opponentId];
    if (opp == null) return;

    final updated = opp.copyWith(life: max(0, opp.life + delta));
    final updatedPlayers = Map<String, PodPlayer>.from(state.players);
    updatedPlayers[opponentId] = updated;
    state = state.copyWith(players: updatedPlayers);

    if (state.isConnected) {
      _lanService.broadcastRoster(updatedPlayers);
    }
  }

  /// Adjusts an opponent's poison counters directly from the table.
  void adjustOpponentPoison(String opponentId, int delta) {
    final opp = state.players[opponentId];
    if (opp == null) return;

    final updated = opp.copyWith(poison: max(0, opp.poison + delta));
    final updatedPlayers = Map<String, PodPlayer>.from(state.players);
    updatedPlayers[opponentId] = updated;
    state = state.copyWith(players: updatedPlayers);

    if (state.isConnected) {
      _lanService.broadcastRoster(updatedPlayers);
    }
  }

  /// Adjusts a manually added opponent's energy counters directly from the table.
  void adjustOpponentEnergy(String opponentId, int delta) {
    final opp = state.players[opponentId];
    if (opp == null) return;

    final updated = opp.copyWith(energy: (opp.energy + delta).clamp(0, 99));
    final updatedPlayers = Map<String, PodPlayer>.from(state.players);
    updatedPlayers[opponentId] = updated;
    state = state.copyWith(players: updatedPlayers);
  }

  /// Adjusts a manually added opponent's rad counters directly from the table.
  void adjustOpponentRad(String opponentId, int delta) {
    final opp = state.players[opponentId];
    if (opp == null) return;

    final updated = opp.copyWith(rad: (opp.rad + delta).clamp(0, 99));
    final updatedPlayers = Map<String, PodPlayer>.from(state.players);
    updatedPlayers[opponentId] = updated;
    state = state.copyWith(players: updatedPlayers);
  }

  /// Resets all manually added local opponents back to [startingLife] and 0
  /// counters, and clears commander damage received on the local player.
  void resetLocalOpponents({int startingLife = 40}) {
    final updatedPlayers = <String, PodPlayer>{};
    for (final entry in state.players.entries) {
      final player = entry.value;
      if (player.id == state.localPlayerId) {
        updatedPlayers[entry.key] = player.copyWith(
          life: startingLife,
          poison: 0,
          commanderTax: 0,
          commanderDamageReceivedFrom: const {},
        );
      } else if (player.isLocalManual) {
        updatedPlayers[entry.key] = player.copyWith(
          life: startingLife,
          poison: 0,
          energy: 0,
          rad: 0,
          commanderDamageReceivedFrom: const {},
        );
      } else {
        updatedPlayers[entry.key] = player;
      }
    }
    state = state.copyWith(players: updatedPlayers);
  }

  /// Renames an opponent or changes their commander name.
  void updateOpponentInfo({
    required String opponentId,
    required String name,
    required String commanderName,
  }) {
    final opp = state.players[opponentId];
    if (opp == null) return;

    final updated = opp.copyWith(
      name: name.trim().isNotEmpty ? name.trim() : opp.name,
      commanderName: commanderName.trim().isNotEmpty
          ? commanderName.trim()
          : opp.commanderName,
    );
    final updatedPlayers = Map<String, PodPlayer>.from(state.players);
    updatedPlayers[opponentId] = updated;
    state = state.copyWith(players: updatedPlayers);

    if (state.isConnected) {
      _lanService.broadcastRoster(updatedPlayers);
    }
  }

  /// Tracks commander damage dealt by YOUR commander to a specific target opponent.
  void dealCommanderDamageTo(String targetPlayerId, int delta) {
    final target = state.players[targetPlayerId];
    if (target == null) return;

    final myId = state.localPlayerId;
    final currentDamage = target.commanderDamageReceivedFrom[myId] ?? 0;
    final newDamage = max(0, currentDamage + delta);

    final updatedDmgMap =
        Map<String, int>.from(target.commanderDamageReceivedFrom);
    updatedDmgMap[myId] = newDamage;

    // MTG rule: Combat damage from a commander also reduces that player's life total:
    final newLife = max(0, target.life - delta);

    final updatedTarget = target.copyWith(
      commanderDamageReceivedFrom: updatedDmgMap,
      life: newLife,
    );

    final updatedPlayers = Map<String, PodPlayer>.from(state.players);
    updatedPlayers[targetPlayerId] = updatedTarget;
    state = state.copyWith(players: updatedPlayers);

    if (state.isConnected) {
      _lanService.broadcastRoster(updatedPlayers);
    }
  }

  void _handleRemoteStateUpdate(Map<String, PodPlayer> incoming) {
    final merged = Map<String, PodPlayer>.from(state.players);

    for (final entry in incoming.entries) {
      if (entry.key != state.localPlayerId) {
        merged[entry.key] = entry.value;
      }
    }

    state = state.copyWith(players: merged);

    // If host, redistribute updated state to all connected clients:
    if (state.isHost) {
      _lanService.broadcastRoster(merged);
    }
  }
}
