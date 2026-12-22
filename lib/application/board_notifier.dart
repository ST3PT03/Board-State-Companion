import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/features/app_features.dart';
import '../domain/commands/board_command.dart';
import '../domain/models/board_state.dart';
import '../domain/models/token_group.dart';
import '../services/audio/sound_effect_service.dart';
import '../services/hardware_sync/sync_transport.dart';
import '../services/scryfall/scryfall_art_service.dart';
import 'app_settings_notifier.dart';
import 'board_reducer.dart';
import 'token_enhancers_notifier.dart';

const String _kBoardStatePrefsKey = 'board_state_companion.board.v1';

/// Provides the UUID generator used for new [TokenGroup] IDs.
final uuidGeneratorProvider = Provider<String Function()>((ref) {
  const uuid = Uuid();
  return uuid.v4;
});

/// Provides the active [SyncTransport].
final syncTransportProvider = Provider<SyncTransport>((ref) {
  const transport = NoopSyncTransport();
  ref.onDispose(transport.dispose);
  return transport;
});

/// Primary Riverpod provider managing the player's MTG [BoardState].
final boardNotifierProvider =
    NotifierProvider<BoardNotifier, BoardState>(BoardNotifier.new);

class BoardNotifier extends Notifier<BoardState> {
  static const int _maxUndoHistory = 30;

  final List<BoardState> _undoHistory = [];
  StreamSubscription<BoardCommand>? _incomingSubscription;
  bool _userModifiedBeforeHydrate = false;

  /// Whether at least one prior [BoardState] is available to restore via [undo].
  bool get canUndo => _undoHistory.isNotEmpty;

  @override
  BoardState build() {
    _undoHistory.clear();
    _userModifiedBeforeHydrate = false;

    final transport = ref.watch(syncTransportProvider);
    _incomingSubscription?.cancel();
    _incomingSubscription = transport.incomingCommands.listen(dispatch);

    ref.onDispose(() {
      _incomingSubscription?.cancel();
      _incomingSubscription = null;
    });

    if (ref.watch(appSettingsPersistenceEnabledProvider)) {
      unawaited(ref.read(scryfallArtServiceProvider).ensureCacheLoaded());
      unawaited(_hydrateFromStorage());
    }

    return BoardState.initial();
  }

  Future<void> _hydrateFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kBoardStatePrefsKey);
      if (raw == null || raw.isEmpty) return;
      if (!ref.mounted || _userModifiedBeforeHydrate) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        state = BoardState.fromJson(decoded);
        _resolveMissingArt(state.tokenGroups);
      }
    } catch (_) {
      // Ignore storage errors in headless tests.
    }
  }

  Future<void> _persistState(BoardState snapshot) async {
    if (!ref.read(appSettingsPersistenceEnabledProvider)) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kBoardStatePrefsKey, jsonEncode(snapshot.toJson()));
    } catch (_) {
      // Ignore storage errors in headless tests.
    }
  }

  /// Applies a [BoardCommand], records undo history, plays tabletop sound
  /// feedback (when enabled), notifies [SyncTransport], and triggers Scryfall
  /// background art resolution for new stacks.
  void dispatch(BoardCommand command) {
    var effectiveCommand = command;
    if (effectiveCommand is CreateTokensCommand) {
      if (effectiveCommand.hasSummoningSickness == null &&
          !ref.read(appSettingsProvider).trackSummoningSickness) {
        effectiveCommand = effectiveCommand.copyWith(
          hasSummoningSickness: false,
        );
      }
      if (AppFeatures.enableTokenEnhancers) {
        final enhancers = ref.read(tokenEnhancersProvider);
        final mult = enhancers.effectiveMultiplier;
        if (mult > 1) {
          final boostedCounters =
              (enhancers.doublesCounters &&
                      effectiveCommand.plusOneCounters > 0)
                  ? effectiveCommand.plusOneCounters * 2
                  : effectiveCommand.plusOneCounters;
          final clampedInput = effectiveCommand.count.clamp(1, kMaxTokenStackCount);
          final safeCount = clampedInput > kMaxTokenStackCount ~/ mult
              ? kMaxTokenStackCount
              : clampedInput * mult;
          effectiveCommand = effectiveCommand.copyWith(
            count: safeCount,
            plusOneCounters: boostedCounters,
          );
        }
      }
    }

    final generateId = ref.read(uuidGeneratorProvider);
    final artService = ref.read(scryfallArtServiceProvider);
    final previousState = state;

    var nextState = applyBoardCommand(
      previousState,
      effectiveCommand,
      generateId: generateId,
    );

    if (nextState == previousState) return;

    final hydratedGroups = nextState.tokenGroups.map((group) {
      if (group.artImageUrl != null) return group;
      final cached = artService.peekCached(group);
      return cached != null ? group.copyWith(artImageUrl: cached) : group;
    }).toList();
    nextState = nextState.copyWith(tokenGroups: hydratedGroups);

    _undoHistory.add(previousState);
    if (_undoHistory.length > _maxUndoHistory) {
      _undoHistory.removeAt(0);
    }

    _userModifiedBeforeHydrate = true;
    state = nextState;
    unawaited(_persistState(nextState));

    _playSoundForCommand(effectiveCommand, previousState: previousState);
    _triggerHapticForCommand(effectiveCommand);

    unawaited(
      ref.read(syncTransportProvider).publishUpdate(
            command: effectiveCommand,
            state: nextState,
          ),
    );

    _resolveMissingArt(nextState.tokenGroups);
  }

  void _playSoundForCommand(
    BoardCommand command, {
    required BoardState previousState,
  }) {
    if (!ref.read(appSettingsProvider).soundEffectsEnabled) return;
    final audio = ref.read(soundEffectServiceProvider);

    final sound = switch (command) {
      CreateTokensCommand() => () {
          final lower = command.name.trim().toLowerCase();
          return (lower == 'treasure' || lower == 'gold')
              ? BoardSound.treasureCreated
              : BoardSound.tokenCreated;
        }(),
      RemoveTokensCommand() => () {
          if (command.isActivation) return BoardSound.artifactSacrificed;
          final targetGroup = command.groupId != null
              ? previousState.findById(command.groupId!)
              : null;
          final targetName =
              (targetGroup?.name ?? command.tokenName ?? '').toLowerCase();
          if (targetName == 'treasure' ||
              targetName == 'gold' ||
              targetName == 'clue' ||
              targetName == 'food' ||
              targetName == 'blood') {
            return BoardSound.artifactSacrificed;
          }
          return BoardSound.tokenRemoved;
        }(),
      ModifyCountersCommand() =>
        command.delta > 0 ? BoardSound.counterAdded : BoardSound.tokenRemoved,
      SetTappedCommand() => BoardSound.tapChanged,
      UntapAllCommand() => BoardSound.tapChanged,
      ClearBoardCommand() => BoardSound.tokenRemoved,
      UpdateTokenGroupCommand() => BoardSound.counterAdded,
    };

    audio.play(sound);
  }

  void _triggerHapticForCommand(BoardCommand command) {
    if (!ref.read(appSettingsProvider).hapticFeedbackEnabled) return;
    final future = switch (command) {
      CreateTokensCommand() ||
      ClearBoardCommand() =>
        HapticFeedback.mediumImpact(),
      RemoveTokensCommand() ||
      ModifyCountersCommand() ||
      UpdateTokenGroupCommand() =>
        HapticFeedback.lightImpact(),
      SetTappedCommand() || UntapAllCommand() => HapticFeedback.selectionClick(),
    };
    unawaited(future.catchError((_) {}));
  }

  void _resolveMissingArt(List<TokenGroup> groups) {
    final artService = ref.read(scryfallArtServiceProvider);
    for (final group in groups) {
      if (group.artImageUrl != null) continue;
      final signature = artService.artSignature(group);
      unawaited(
        artService.resolveArtUrl(group).then((url) {
          if (url != null && ref.mounted) {
            setTokenArt(
              groupId: group.id,
              artSignature: signature,
              artImageUrl: url,
            );
          }
        }),
      );
    }
  }

  /// Attaches a resolved Scryfall [artImageUrl] to matching stacks without
  /// pushing an entry onto [_undoHistory].
  void setTokenArt({
    required String groupId,
    String? artSignature,
    required String artImageUrl,
  }) {
    final artService = ref.read(scryfallArtServiceProvider);
    final target = state.findById(groupId);
    final expectedSig =
        artSignature ?? (target != null ? artService.artSignature(target) : null);
    if (expectedSig == null) return;

    var changed = false;
    final updatedGroups = state.tokenGroups.map((g) {
      if (g.id == groupId ||
          (g.artImageUrl == null &&
              artService.artSignature(g) == expectedSig)) {
        if (g.artImageUrl != artImageUrl) {
          changed = true;
          return g.copyWith(artImageUrl: artImageUrl);
        }
      }
      return g;
    }).toList();

    if (changed) {
      state = state.copyWith(tokenGroups: updatedGroups);
    }
  }

  /// Updates [artImageUrl] for all stacks whose canonical name matches [tokenName].
  void setTokenArtByName({
    required String tokenName,
    required String artImageUrl,
  }) {
    final targetCanonical = canonicalizeTokenNoun(tokenName);
    if (targetCanonical.isEmpty) return;

    var changed = false;
    final updatedGroups = state.tokenGroups.map((g) {
      if (canonicalizeTokenNoun(g.name) == targetCanonical &&
          g.artImageUrl != artImageUrl) {
        changed = true;
        return g.copyWith(artImageUrl: artImageUrl);
      }
      return g;
    }).toList();

    if (changed) {
      _userModifiedBeforeHydrate = true;
      final nextState = state.copyWith(tokenGroups: updatedGroups);
      state = nextState;
      unawaited(_persistState(nextState));
    }
  }

  /// Reorders token stacks on the battlefield.
  void reorderGroups(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= state.tokenGroups.length) return;
    var targetIndex = newIndex;
    if (oldIndex < targetIndex) {
      targetIndex -= 1;
    }
    if (targetIndex < 0 || targetIndex >= state.tokenGroups.length) return;
    if (oldIndex == targetIndex) return;

    final nextList = List<TokenGroup>.of(state.tokenGroups);
    final moved = nextList.removeAt(oldIndex);
    nextList.insert(targetIndex, moved);

    _undoHistory.add(state);
    if (_undoHistory.length > _maxUndoHistory) {
      _undoHistory.removeAt(0);
    }

    _userModifiedBeforeHydrate = true;
    final nextState = state.copyWith(tokenGroups: nextList);
    state = nextState;
    unawaited(_persistState(nextState));
  }

  /// Reverts the most recent board mutation.
  bool undo() {
    if (_undoHistory.isEmpty) return false;
    final previous = _undoHistory.removeLast();
    _userModifiedBeforeHydrate = true;
    state = previous;
    unawaited(_persistState(previous));
    return true;
  }
}
